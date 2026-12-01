extends Node3D
## Model Editor: build low-poly models out of primitive parts (box,
## cylinder, cone, sphere, ring). Saved models show up under "My Models"
## in the Level Editor, as props or as NPC bodies.
##
## Mouse: left = select part / drag it (moves across the screen plane),
## right-drag = orbit, middle-drag = pan, wheel = zoom.
## Keys: arrows move X/Z, PgUp/PgDn move Y (Shift: bigger steps),
## Q/E turn, R/F tilt, T/G roll, +/- resize, M mirror copy,
## Ctrl+D duplicate, Del delete, Ctrl+Z undo, Ctrl+S save.

const Models := preload("res://scripts/models.gd")
const OgreModel := preload("res://scripts/ogre_model.gd")
const Form := preload("res://scripts/editor/form.gd")
const LP := preload("res://scripts/lowpoly.gd")

var app = null
## Model id to open on start ("" = new model).
var open_id := ""

var model := {}
var selected := -1
var snap_on := true
var undo: Array = []

var camera: Camera3D
var yaw := -35.0
var pitch := -22.0
var dist := 8.5
var target := Vector3(0, 1.4, 0)
var vis: Node3D
var ref_ogre: Node3D

var _orbiting := false
var _panning := false
var _dragging := false
var _drag_plane := Plane()
var _drag_offset := Vector3.ZERO
var _drag_undo_pushed := false

var ui: Control
var form
var parts_list: ItemList
var open_menu: OptionButton
var status: Label
var tri_label: Label


func _ready() -> void:
	_build_stage()
	_build_ui()
	if open_id != "" and Library.models.has(open_id):
		load_model(Library.models[open_id])
	else:
		new_model()


# --- Stage --------------------------------------------------------------------

func _build_stage() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.11, 0.1, 0.085)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.52, 0.46)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 35, 0)
	sun.light_energy = 0.9
	sun.shadow_enabled = true
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, -150, 0)
	fill.light_energy = 0.3
	add_child(fill)

	# Floor + grid (0.5 m squares, 1 m lines brighter)
	LP.part(self, LP.cyl(6.0, 6.0, 0.02, 24), LP.mat(Color(0.17, 0.155, 0.13)), Vector3(0, -0.011, 0))
	var im := ImmediateMesh.new()
	var grid_mat := StandardMaterial3D.new()
	grid_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	grid_mat.vertex_color_use_as_albedo = true
	im.surface_begin(Mesh.PRIMITIVE_LINES, grid_mat)
	for k in range(-10, 11):
		var c := Color(0.42, 0.36, 0.26) if k % 2 == 0 else Color(0.27, 0.24, 0.19)
		if k == 0:
			c = Color(0.6, 0.5, 0.3)
		var x := k * 0.5
		im.surface_set_color(c)
		im.surface_add_vertex(Vector3(x, 0.001, -5))
		im.surface_set_color(c)
		im.surface_add_vertex(Vector3(x, 0.001, 5))
		im.surface_set_color(c)
		im.surface_add_vertex(Vector3(-5, 0.001, x))
		im.surface_set_color(c)
		im.surface_add_vertex(Vector3(5, 0.001, x))
	im.surface_end()
	var grid := MeshInstance3D.new()
	grid.mesh = im
	grid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(grid)
	# Front marker: models face -Z (the arrow points where they look).
	LP.part(self, LP.cyl(0.0, 0.18, 0.4, 3), LP.mat(Color(0.86, 0.7, 0.4), 0.0, true),
			Vector3(0, 0.02, -5.4), Vector3(-90, 0, 0), Vector3.ONE, false)

	ref_ogre = OgreModel.build(Color(0.3, 0.27, 0.23), Color(0.6, 0.4, 0.2))
	ref_ogre.position = Vector3(3.4, 0, -1.2)
	ref_ogre.rotation_degrees.y = -60
	add_child(ref_ogre)

	camera = Camera3D.new()
	camera.fov = 45.0
	camera.near = 0.05
	camera.far = 200.0
	add_child(camera)
	camera.current = true
	_update_camera()


func _update_camera() -> void:
	var b := Basis.from_euler(Vector3(deg_to_rad(pitch), deg_to_rad(yaw), 0))
	camera.global_position = target + b * Vector3(0, 0, dist)
	camera.look_at(target, Vector3.UP)


# --- Model data -------------------------------------------------------------------

func new_model() -> void:
	model = {"id": "", "name": "New Model", "parts": [Models.new_part("box")]}
	_after_load()
	_set_status("New model. Add parts on the left, drag them around, colour them on the right.")


func load_model(d: Dictionary) -> void:
	model = d.duplicate(true)
	if not model.has("parts"):
		model["parts"] = []
	_after_load()
	_set_status("Opened " + str(model.get("name", "")))


func _after_load() -> void:
	selected = -1
	undo.clear()
	rebuild()
	_refresh_list()
	_refresh_inspector()
	_refresh_open_menu()


func rebuild() -> void:
	if vis != null:
		remove_child(vis)
		vis.queue_free()
	vis = Models.build(model)
	add_child(vis)
	if selected >= 0 and selected < vis.get_child_count():
		LP.highlight(vis.get_child(selected), true)
	if tri_label:
		tri_label.text = "Triangles: %d   (an ogre is about 700)" % Models.tri_count(model)


func _push_undo() -> void:
	undo.append(model.duplicate(true))
	if undo.size() > 100:
		undo.pop_front()


func _undo() -> void:
	if undo.is_empty():
		_set_status("Nothing to undo.")
		return
	model = undo.pop_back()
	if selected >= model.parts.size():
		selected = -1
	rebuild()
	_refresh_list()
	_refresh_inspector()


func _part() -> Dictionary:
	if selected < 0 or selected >= model.parts.size():
		return {}
	return model.parts[selected]


func add_part(shape: String) -> void:
	_push_undo()
	var p := Models.new_part(shape)
	var colors := ["#8a7a62", "#6b5a48", "#a8946e", "#4d4136", "#b5603a", "#3e4a3a"]
	p.color = colors[model.parts.size() % colors.size()]
	model.parts.append(p)
	select(model.parts.size() - 1)
	rebuild()
	_refresh_list()


func select(i: int) -> void:
	selected = i
	rebuild()
	if parts_list:
		if i >= 0:
			parts_list.select(i)
		else:
			parts_list.deselect_all()
	_refresh_inspector()


func delete_part() -> void:
	if selected < 0:
		return
	_push_undo()
	model.parts.remove_at(selected)
	selected = -1
	rebuild()
	_refresh_list()
	_refresh_inspector()


func duplicate_part(mirror := false) -> void:
	if selected < 0:
		return
	_push_undo()
	var p: Dictionary = _part().duplicate(true)
	if mirror:
		# Mirror across the model's centre line (X = 0).
		p.pos = [-float(p.pos[0]), float(p.pos[1]), float(p.pos[2])]
		p.rot = [float(p.rot[0]), -float(p.rot[1]), -float(p.rot[2])]
	else:
		p.pos = [float(p.pos[0]) + 0.25, float(p.pos[1]), float(p.pos[2])]
	model.parts.append(p)
	select(model.parts.size() - 1)
	_refresh_list()


func _change(key: String, value, refresh_form := false) -> void:
	if selected < 0:
		return
	model.parts[selected][key] = value
	rebuild()
	if key == "shape":
		_refresh_list()
	if refresh_form:
		call_deferred("_refresh_inspector")


func _nudge(axis: int, amount: float) -> void:
	if selected < 0:
		return
	_push_undo()
	var p := _part()
	p.pos[axis] = snappedf(float(p.pos[axis]) + amount, 0.001)
	rebuild()
	_refresh_inspector()


func _turn(axis: int, deg: float) -> void:
	if selected < 0:
		return
	_push_undo()
	var p := _part()
	p.rot[axis] = fposmod(float(p.rot[axis]) + deg + 180.0, 360.0) - 180.0
	rebuild()
	_refresh_inspector()


func _resize(factor: float) -> void:
	if selected < 0:
		return
	_push_undo()
	var p := _part()
	p.size = [float(p.size[0]) * factor, float(p.size[1]) * factor, float(p.size[2]) * factor]
	rebuild()
	_refresh_inspector()


# --- Saving -------------------------------------------------------------------------

func save() -> void:
	var id := Library.save_model(model)
	_refresh_open_menu()
	_set_status("Saved \"%s\" (id: %s). It's now in the Level Editor under My Models." % [model.get("name", ""), id])


func export_model() -> void:
	if str(model.get("id", "")) == "":
		save()
	_set_status(Library.export_json(model, str(model.id) + ".model"))


func import_file() -> void:
	Library.import_json(_on_imported)


func _on_imported(d: Dictionary) -> void:
	if d.has("parts"):
		load_model(d)
		save()
	else:
		_set_status("That file isn't a model.")


# --- Input ----------------------------------------------------------------------------

func _typing() -> bool:
	var f := get_viewport().gui_get_focus_owner()
	return f is LineEdit or f is TextEdit


func _pick(screen: Vector2) -> int:
	var from := camera.project_ray_origin(screen)
	var dir := camera.project_ray_normal(screen)
	var best := -1
	var best_d := INF
	for i in vis.get_child_count():
		var mi: MeshInstance3D = vis.get_child(i)
		var inv := mi.global_transform.affine_inverse()
		var hit = mi.get_aabb().intersects_ray(inv * from, inv.basis * dir)
		if hit == null:
			continue
		var d := from.distance_to(mi.global_transform * hit)
		if d < best_d:
			best_d = d
			best = i
	return best


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		match mb.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				dist = clampf(dist * 0.9, 1.0, 40.0)
				_update_camera()
			MOUSE_BUTTON_WHEEL_DOWN:
				dist = clampf(dist * 1.1, 1.0, 40.0)
				_update_camera()
			MOUSE_BUTTON_RIGHT:
				_orbiting = mb.pressed
			MOUSE_BUTTON_MIDDLE:
				_panning = mb.pressed
			MOUSE_BUTTON_LEFT:
				if mb.pressed:
					get_viewport().gui_release_focus()
					_left_press(mb.position)
				else:
					if _dragging:
						_refresh_inspector()
					_dragging = false
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event
		if _orbiting:
			yaw -= mm.relative.x * 0.4
			pitch = clampf(pitch - mm.relative.y * 0.4, -89.0, 89.0)
			_update_camera()
		elif _panning:
			var right := camera.global_transform.basis.x
			var up := camera.global_transform.basis.y
			target += (-right * mm.relative.x + up * mm.relative.y) * dist * 0.0018
			_update_camera()
		elif _dragging:
			_drag_to(mm.position)
	elif event is InputEventKey and event.pressed and not _typing():
		_key(event)


func _left_press(screen: Vector2) -> void:
	var i := _pick(screen)
	if i < 0:
		select(-1)
		return
	if i != selected:
		select(i)
	var p := _part()
	var center := Models.v3(p.pos)
	_drag_plane = Plane(-camera.global_transform.basis.z, center)
	var hit = _drag_plane.intersects_ray(camera.project_ray_origin(screen), camera.project_ray_normal(screen))
	if hit != null:
		_drag_offset = center - hit
		_dragging = true
		_drag_undo_pushed = false


func _drag_to(screen: Vector2) -> void:
	var hit = _drag_plane.intersects_ray(camera.project_ray_origin(screen), camera.project_ray_normal(screen))
	if hit == null or selected < 0:
		return
	if not _drag_undo_pushed:
		_push_undo()
		_drag_undo_pushed = true
	var p: Vector3 = hit + _drag_offset
	if snap_on:
		p = p.snapped(Vector3.ONE * 0.05)
	_part().pos = [p.x, p.y, p.z]
	rebuild()


func _key(e: InputEventKey) -> void:
	var step := 0.25 if e.shift_pressed else 0.05
	var deg := 45.0 if e.shift_pressed else 15.0
	if e.ctrl_pressed or e.meta_pressed:
		match e.keycode:
			KEY_Z:
				_undo()
			KEY_D:
				duplicate_part()
			KEY_S:
				save()
		return
	match e.keycode:
		KEY_LEFT:
			_nudge(0, -step)
		KEY_RIGHT:
			_nudge(0, step)
		KEY_UP:
			_nudge(2, -step)
		KEY_DOWN:
			_nudge(2, step)
		KEY_PAGEUP:
			_nudge(1, step)
		KEY_PAGEDOWN:
			_nudge(1, -step)
		KEY_Q:
			_turn(1, deg)
		KEY_E:
			_turn(1, -deg)
		KEY_R:
			_turn(0, deg)
		KEY_F:
			_turn(0, -deg)
		KEY_T:
			_turn(2, deg)
		KEY_G:
			_turn(2, -deg)
		KEY_EQUAL, KEY_KP_ADD:
			_resize(1.1)
		KEY_MINUS, KEY_KP_SUBTRACT:
			_resize(1.0 / 1.1)
		KEY_M:
			duplicate_part(true)
		KEY_DELETE, KEY_BACKSPACE:
			delete_part()
		KEY_ESCAPE:
			select(-1)


# --- UI -------------------------------------------------------------------------------

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.theme = Form.make_theme()
	layer.add_child(ui)

	var top := PanelContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = 44
	ui.add_child(top)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	top.add_child(bar)
	var title := Label.new()
	title.text = "MODEL EDITOR"
	title.add_theme_color_override("font_color", Form.GOLD)
	title.add_theme_font_size_override("font_size", 17)
	bar.add_child(title)
	for spec in [["New", new_model], ["Save", save], ["Export", export_model], ["Import", import_file]]:
		bar.add_child(_btn(spec[0], spec[1]))
	open_menu = OptionButton.new()
	open_menu.focus_mode = Control.FOCUS_NONE
	open_menu.custom_minimum_size.x = 180
	open_menu.item_selected.connect(_on_open_selected)
	bar.add_child(open_menu)
	var snap := CheckBox.new()
	snap.text = "Snap"
	snap.button_pressed = true
	snap.focus_mode = Control.FOCUS_NONE
	snap.toggled.connect(_on_snap_toggled)
	bar.add_child(snap)
	var ogre := CheckBox.new()
	ogre.text = "Ogre for scale"
	ogre.button_pressed = true
	ogre.focus_mode = Control.FOCUS_NONE
	ogre.toggled.connect(_on_ogre_toggled)
	bar.add_child(ogre)
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(fill)
	bar.add_child(_btn("Level Editor", _go_level_editor))
	bar.add_child(_btn("Menu", _go_menu))

	# Left: add parts + part list
	var left := PanelContainer.new()
	left.anchor_bottom = 1
	left.offset_top = 50
	left.offset_bottom = -30
	left.offset_left = 6
	left.offset_right = 206
	ui.add_child(left)
	var lv := VBoxContainer.new()
	left.add_child(lv)
	var add_label := Label.new()
	add_label.text = "ADD PART"
	add_label.add_theme_color_override("font_color", Form.GOLD)
	add_label.add_theme_font_size_override("font_size", 12)
	lv.add_child(add_label)
	var grid := GridContainer.new()
	grid.columns = 2
	lv.add_child(grid)
	for s in Models.SHAPES:
		var b := _btn(s[1], add_part.bind(s[0]))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(b)
	var parts_label := Label.new()
	parts_label.text = "PARTS"
	parts_label.add_theme_color_override("font_color", Form.GOLD)
	parts_label.add_theme_font_size_override("font_size", 12)
	lv.add_child(parts_label)
	parts_list = ItemList.new()
	parts_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parts_list.focus_mode = Control.FOCUS_NONE
	parts_list.item_selected.connect(select)
	lv.add_child(parts_list)
	var row := HBoxContainer.new()
	lv.add_child(row)
	for spec in [["Copy", duplicate_part.bind(false)], ["Mirror", duplicate_part.bind(true)],
			["Delete", delete_part]]:
		var b := _btn(spec[0], spec[1])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	lv.add_child(_btn("Undo  (Ctrl+Z)", _undo))
	tri_label = Label.new()
	tri_label.add_theme_font_size_override("font_size", 12)
	tri_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lv.add_child(tri_label)

	# Right: inspector
	var right := PanelContainer.new()
	right.anchor_left = 1
	right.anchor_right = 1
	right.anchor_bottom = 1
	right.offset_left = -370
	right.offset_right = -6
	right.offset_top = 50
	right.offset_bottom = -30
	ui.add_child(right)
	var rscroll := ScrollContainer.new()
	rscroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(rscroll)
	form = Form.new()
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_theme_constant_override("separation", 6)
	rscroll.add_child(form)

	status = Label.new()
	status.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	status.offset_top = -26
	status.offset_left = 214
	status.offset_right = -376
	status.clip_text = true
	status.add_theme_font_size_override("font_size", 12)
	ui.add_child(status)


func _btn(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	return b


func _on_snap_toggled(v: bool) -> void:
	snap_on = v


func _on_ogre_toggled(v: bool) -> void:
	ref_ogre.visible = v


func _go_level_editor() -> void:
	if app:
		app.open_level_editor("")


func _go_menu() -> void:
	if app:
		app.show_menu()


func _refresh_list() -> void:
	if parts_list == null:
		return
	parts_list.clear()
	for i in model.parts.size():
		var p: Dictionary = model.parts[i]
		var shape_name := str(p.get("shape", "box")).capitalize()
		if p.get("shape", "") == "torus":
			shape_name = "Ring"
		parts_list.add_item("%d. %s" % [i + 1, shape_name])
		parts_list.set_item_custom_fg_color(i, Color(str(p.get("color", "#ffffff"))).lightened(0.35))
	if selected >= 0 and selected < model.parts.size():
		parts_list.select(selected)


func _refresh_open_menu() -> void:
	if open_menu == null:
		return
	open_menu.clear()
	open_menu.add_item("Open model…", 0)
	var ids := Library.models.keys()
	ids.sort()
	for k in ids.size():
		open_menu.add_item(str(Library.models[ids[k]].get("name", ids[k])), k + 1)
		open_menu.set_item_metadata(k + 1, ids[k])
	open_menu.select(0)


func _on_open_selected(idx: int) -> void:
	if idx <= 0:
		return
	var id: String = open_menu.get_item_metadata(idx)
	if Library.models.has(id):
		load_model(Library.models[id])


func _set_status(text: String) -> void:
	if status:
		status.text = text + "     ·  Left: pick/drag   Right-drag: orbit   Middle-drag: pan   Wheel: zoom   Arrows/PgUp/PgDn move   Q/E R/F T/G rotate   +/- size   M mirror"


func _refresh_inspector() -> void:
	if form == null:
		return
	form.clear()
	if selected < 0 or selected >= model.parts.size():
		form.header("Model")
		form.line("Name", str(model.get("name", "")), _on_name_changed)
		form.note("ID: " + (str(model.id) if str(model.get("id", "")) != "" else "(set on first save)"))
		form.note("%d parts." % model.parts.size())
		form.spacer(8)
		form.note("Add parts on the left. Click a part to select it, drag to move it across the screen, or use the fields here for exact values.")
		form.note("Models face the gold arrow (−Z). The origin (centre of the grid) sits on the ground where the model is placed.")
		form.note("Tip: build one side, then use Mirror to copy parts to the other side.")
		return
	var p := _part()
	form.header("Part %d" % (selected + 1))
	form.choice("Shape", Models.SHAPES, str(p.get("shape", "box")), _on_shape_changed)
	form.color("Colour", Color(str(p.get("color", "#8a7a62"))), _on_color_changed)
	form.check("Glow", bool(p.get("glow", false)), _on_glow_changed)
	form.vec3("Position", p.pos, 0.05, _on_pos_changed)
	form.vec3("Rotation", p.rot, 5.0, _on_rot_changed)
	form.vec3("Size", p.size, 0.05, _on_size_changed)
	var shape: String = p.get("shape", "box")
	if shape != "box":
		form.number("Sides", float(p.get("sides", 8)), 3, 32, 1, _on_sides_changed)
	if shape == "cylinder" or shape == "cone":
		form.number("Top width", float(p.get("taper", 1.0)), 0, 3, 0.05, _on_taper_changed)
		form.note("Top width: 1 = straight, 0 = point, above 1 = flares out.")
	if shape == "torus":
		form.number("Thickness", float(p.get("taper", 0.3)), 0.05, 0.95, 0.05, _on_taper_changed)
	form.note("Low sides = chunkier, lower poly.")
	form.spacer(8)
	form.buttons([["Copy", duplicate_part.bind(false)], ["Mirror", duplicate_part.bind(true)],
			["Delete", delete_part]])


func _on_name_changed(v: String) -> void:
	model["name"] = v


func _on_shape_changed(v: String) -> void:
	_push_undo()
	_change("shape", v, true)


func _on_color_changed(c: Color) -> void:
	_change("color", "#" + c.to_html(false))
	_refresh_list()


func _on_glow_changed(v: bool) -> void:
	_push_undo()
	_change("glow", v)


func _on_pos_changed(v: Array) -> void:
	_change("pos", v)


func _on_rot_changed(v: Array) -> void:
	_change("rot", v)


func _on_size_changed(v: Array) -> void:
	_change("size", v)


func _on_sides_changed(v: float) -> void:
	_change("sides", int(v))


func _on_taper_changed(v: float) -> void:
	_change("taper", v)
