extends Node3D
## Level Editor: place props, ogre NPCs, spawn points and doors, then
## playtest. Levels are plain data (see areas/custom_area.gd) saved by
## the Library autoload.
##
## Mouse: left = select / place / drag, right or middle drag = pan,
## wheel = zoom. Keys: WASD pan, Q/E rotate (Shift: 90°), +/- scale,
## PgUp/PgDn raise/lower, Del delete, Ctrl+D duplicate, Ctrl+Z undo,
## Ctrl+S save, F focus, G toggle snap, Esc back to the Select tool.

const CustomArea := preload("res://scripts/areas/custom_area.gd")
const Prefabs := preload("res://scripts/prefabs.gd")
const Form := preload("res://scripts/editor/form.gd")
const LP := preload("res://scripts/lowpoly.gd")
const Content := preload("res://scripts/data/content.gd")

const CAM_OFFSET := Vector3(12, 15, 12)
const SNAP := 0.5
const ACTIONS := [
	["none", "Nothing (scenery)"], ["examine", "Examine (show description)"],
	["pickup", "Pick up (item)"], ["door", "Door (go to a level)"], ["talk", "Talk / read"],
]

var app = null
## Level id to open on start ("" = new level).
var open_id := ""

var level := {}
var area = null
var camera: Camera3D
var cam_target := Vector3.ZERO
var selected := -1
var tool := ""
var snap_on := true
var undo: Array = []

var _dragging := false
var _drag_offset := Vector3.ZERO
var _drag_undo_pushed := false
var _panning := false
var _rebuild_queued := false

var ui: Control
var form
var palette: VBoxContainer
var tool_group := ButtonGroup.new()
var open_menu: OptionButton
var status: Label
var snap_box: CheckBox


func _ready() -> void:
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 22.0
	camera.near = 0.1
	camera.far = 300.0
	add_child(camera)
	camera.current = true
	camera.global_position = CAM_OFFSET
	camera.look_at(Vector3.ZERO, Vector3.UP)
	_build_ui()
	Library.changed.connect(_on_library_changed)
	if open_id != "" and Library.levels.has(open_id):
		load_level(Library.levels[open_id])
	else:
		new_level()


# --- Level data ---------------------------------------------------------------

func new_level() -> void:
	level = {
		"id": "", "name": "New Level", "width": 32, "depth": 32,
		"ground": "mud", "env": "waste", "zoom": 18, "next_uid": 2,
		"objects": [{"type": "spawn", "uid": 1, "spawn_id": "start", "pos": [0, 0, 0], "rot": 0, "scale": 1}],
	}
	_after_load()
	_set_status("New level. Pick something from the palette and click the ground.")


func load_level(d: Dictionary) -> void:
	level = d.duplicate(true)
	if not level.has("objects"):
		level["objects"] = []
	_after_load()
	_set_status("Opened " + str(level.get("name", "")))


func _after_load() -> void:
	selected = -1
	undo.clear()
	cam_target = Vector3.ZERO
	rebuild()
	_refresh_inspector()
	_refresh_open_menu()


func rebuild() -> void:
	if area != null:
		remove_child(area)
		area.queue_free()
	area = CustomArea.new()
	area.level = level
	area.level_id = str(level.get("id", ""))
	area.edit_mode = true
	add_child(area)
	area.build()
	_highlight(true)


func _queue_rebuild() -> void:
	if not _rebuild_queued:
		_rebuild_queued = true
		call_deferred("_do_rebuild")


func _do_rebuild() -> void:
	_rebuild_queued = false
	rebuild()


func _push_undo() -> void:
	undo.append(level.duplicate(true))
	if undo.size() > 80:
		undo.pop_front()


func _undo() -> void:
	if undo.is_empty():
		_set_status("Nothing to undo.")
		return
	level = undo.pop_back()
	if selected >= level.objects.size():
		selected = -1
	rebuild()
	_refresh_inspector()
	_set_status("Undone.")


func _next_uid() -> int:
	var uid := int(level.get("next_uid", 1))
	for o in level.objects:
		uid = maxi(uid, int(o.get("uid", 0)) + 1)
	level["next_uid"] = uid + 1
	return uid


func _snap(v: float) -> float:
	return snappedf(v, SNAP) if snap_on else v


# --- Objects ------------------------------------------------------------------

func place(tool_id: String, p: Vector3) -> void:
	_push_undo()
	var o := {"uid": _next_uid(), "pos": [_snap(p.x), 0.0, _snap(p.z)], "rot": 0.0, "scale": 1.0}
	if tool_id == "npc":
		o.merge({"type": "npc", "name": "Ogre", "model": "ogre", "robe": "#6b5a48",
				"eyes": "#ff8c33", "say": "", "dialogue": "", "bark": false, "wander": 2.0})
	elif tool_id == "spawn":
		o.merge({"type": "spawn", "spawn_id": "spawn_%d" % int(o.uid)})
	elif tool_id.begins_with("door:"):
		var m := tool_id.substr(5)
		o.merge({"type": "prop", "model": m, "name": Prefabs.display_name(m), "action": "door",
				"target": "desert", "target_spawn": "start", "solid": Prefabs.default_solid(m), "desc": ""})
	else:
		var m := tool_id.substr(5)
		var nice := Prefabs.display_name(m)
		if m.begins_with("custom:"):
			nice = str(Library.models.get(m.substr(7), {}).get("name", "Model"))
		o.merge({"type": "prop", "model": m, "name": nice, "action": "none",
				"solid": Prefabs.default_solid(m), "desc": ""})
	level.objects.append(o)
	rebuild()
	select(level.objects.size() - 1)


func select(i: int) -> void:
	_highlight(false)
	selected = i
	_highlight(true)
	_refresh_inspector()


func _highlight(on: bool) -> void:
	if area == null or selected < 0 or selected >= area.object_nodes.size():
		return
	var n = area.object_nodes[selected]
	if n != null and is_instance_valid(n):
		LP.highlight(n, on)


func _sel_node() -> Node3D:
	if area == null or selected < 0 or selected >= area.object_nodes.size():
		return null
	return area.object_nodes[selected]


func delete_selected() -> void:
	if selected < 0:
		return
	_push_undo()
	level.objects.remove_at(selected)
	selected = -1
	rebuild()
	_refresh_inspector()


func duplicate_selected() -> void:
	if selected < 0:
		return
	_push_undo()
	var o: Dictionary = level.objects[selected].duplicate(true)
	o["uid"] = _next_uid()
	o["pos"] = [float(o.pos[0]) + 1.5, float(o.pos[1]), float(o.pos[2]) + 1.5]
	if o.get("type", "") == "spawn":
		o["spawn_id"] = "spawn_%d" % int(o.uid)
	level.objects.append(o)
	rebuild()
	select(level.objects.size() - 1)


func _rotate_selected(deg: float) -> void:
	if selected < 0:
		return
	_push_undo()
	var o: Dictionary = level.objects[selected]
	o["rot"] = fposmod(float(o.get("rot", 0)) + deg, 360.0)
	var n := _sel_node()
	if n:
		n.rotation.y = deg_to_rad(o.rot)
	_refresh_inspector()


func _scale_selected(delta: float) -> void:
	if selected < 0:
		return
	_push_undo()
	var o: Dictionary = level.objects[selected]
	o["scale"] = clampf(snappedf(float(o.get("scale", 1)) + delta, 0.05), 0.1, 20.0)
	_queue_rebuild()
	_refresh_inspector()


func _raise_selected(dy: float) -> void:
	if selected < 0:
		return
	_push_undo()
	var o: Dictionary = level.objects[selected]
	o.pos[1] = float(o.pos[1]) + dy
	var n := _sel_node()
	if n:
		n.position.y = o.pos[1]
	_refresh_inspector()


func _set_field(key: String, value, rebuild_after := false, refresh_form := false) -> void:
	if selected < 0:
		return
	level.objects[selected][key] = value
	if rebuild_after:
		_queue_rebuild()
	if refresh_form:
		call_deferred("_refresh_inspector")


func _set_level_field(key: String, value, rebuild_after := false) -> void:
	level[key] = value
	if rebuild_after:
		_queue_rebuild()


# --- Saving / playtest ------------------------------------------------------------

func save() -> void:
	var id := Library.save_level(level)
	area.level_id = id
	_refresh_open_menu()
	_set_status("Saved \"%s\" (id: %s)." % [level.get("name", ""), id])


func export_level() -> void:
	if str(level.get("id", "")) == "":
		save()
	_set_status(Library.export_json(level, str(level.id) + ".level"))


func import_file() -> void:
	Library.import_json(_on_imported)


func _on_imported(d: Dictionary) -> void:
	if d.has("objects"):
		load_level(d)
		save()
	elif d.has("parts"):
		Library.save_model(d)
		_set_status("Imported model \"%s\" into My Models." % d.get("name", ""))
	else:
		_set_status("That file isn't a level or model.")


func playtest() -> void:
	save()
	if app != null:
		app.playtest(str(level.id))


func _on_library_changed() -> void:
	_build_palette()
	_refresh_open_menu()


# --- Input ----------------------------------------------------------------------

func _typing() -> bool:
	var f := get_viewport().gui_get_focus_owner()
	return f is LineEdit or f is TextEdit


func _process(delta: float) -> void:
	if not _typing():
		var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
		if input != Vector2.ZERO:
			var yaw := atan2(CAM_OFFSET.x, CAM_OFFSET.z)
			var dir := Vector3(input.x, 0, input.y).rotated(Vector3.UP, yaw)
			cam_target += dir * camera.size * 0.9 * delta
	camera.global_position = cam_target + CAM_OFFSET


func _ground_at(screen: Vector2):
	var from := camera.project_ray_origin(screen)
	var dir := camera.project_ray_normal(screen)
	return Plane(Vector3.UP, 0.0).intersects_ray(from, dir)


func _pick(screen: Vector2) -> int:
	var from := camera.project_ray_origin(screen)
	var q := PhysicsRayQueryParameters3D.create(from, from + camera.project_ray_normal(screen) * 400.0)
	q.collision_mask = 3
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return -1
	var n = hit.collider
	while n != null and n != area:
		if n.has_meta("obj"):
			return int(n.get_meta("obj"))
		n = n.get_parent()
	return -1


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			camera.size = clampf(camera.size - 1.5, 6.0, 80.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			camera.size = clampf(camera.size + 1.5, 6.0, 80.0)
		elif mb.button_index == MOUSE_BUTTON_RIGHT or mb.button_index == MOUSE_BUTTON_MIDDLE:
			_panning = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				get_viewport().gui_release_focus()
				_left_press(mb.position)
			else:
				if _dragging:
					_refresh_inspector()
				_dragging = false
	elif event is InputEventMouseMotion:
		var mm: InputEventMouseMotion = event
		if _panning:
			var a = _ground_at(mm.position - mm.relative)
			var b = _ground_at(mm.position)
			if a != null and b != null:
				cam_target += a - b
		elif _dragging and selected >= 0:
			_drag_to(mm.position)
	elif event is InputEventKey and event.pressed and not _typing():
		_key(event)


func _left_press(screen: Vector2) -> void:
	if tool != "":
		var g = _ground_at(screen)
		if g != null:
			place(tool, g)
		return
	var i := _pick(screen)
	if i < 0:
		select(-1)
		return
	select(i)
	var g = _ground_at(screen)
	if g != null:
		var o: Dictionary = level.objects[i]
		_drag_offset = Vector3(float(o.pos[0]), 0, float(o.pos[2])) - Vector3(g.x, 0, g.z)
		_dragging = true
		_drag_undo_pushed = false


func _drag_to(screen: Vector2) -> void:
	var g = _ground_at(screen)
	if g == null:
		return
	if not _drag_undo_pushed:
		_push_undo()
		_drag_undo_pushed = true
	var o: Dictionary = level.objects[selected]
	var p: Vector3 = g + _drag_offset
	o.pos[0] = _snap(p.x)
	o.pos[2] = _snap(p.z)
	var n := _sel_node()
	if n:
		n.position = Vector3(o.pos[0], float(o.pos[1]), o.pos[2])


func _key(e: InputEventKey) -> void:
	var shift := e.shift_pressed
	if e.ctrl_pressed or e.meta_pressed:
		match e.keycode:
			KEY_Z:
				_undo()
			KEY_D:
				duplicate_selected()
			KEY_S:
				save()
		return
	match e.keycode:
		KEY_DELETE, KEY_BACKSPACE:
			delete_selected()
		KEY_Q:
			_rotate_selected(-90.0 if shift else -15.0)
		KEY_E:
			_rotate_selected(90.0 if shift else 15.0)
		KEY_EQUAL, KEY_KP_ADD:
			_scale_selected(0.1)
		KEY_MINUS, KEY_KP_SUBTRACT:
			_scale_selected(-0.1)
		KEY_PAGEUP:
			_raise_selected(0.25)
		KEY_PAGEDOWN:
			_raise_selected(-0.25)
		KEY_F:
			if selected >= 0:
				var o: Dictionary = level.objects[selected]
				cam_target = Vector3(float(o.pos[0]), 0, float(o.pos[2]))
		KEY_G:
			snap_on = not snap_on
			snap_box.set_pressed_no_signal(snap_on)
		KEY_ESCAPE:
			_set_tool("")
			select(-1)


# --- UI ---------------------------------------------------------------------------

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.theme = Form.make_theme()
	layer.add_child(ui)

	# Top bar
	var top := PanelContainer.new()
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_bottom = 44
	ui.add_child(top)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 6)
	top.add_child(bar)
	var title := Label.new()
	title.text = "LEVEL EDITOR"
	title.add_theme_color_override("font_color", Form.GOLD)
	title.add_theme_font_size_override("font_size", 17)
	bar.add_child(title)
	for spec in [["New", new_level], ["Save", save], ["Export", export_level], ["Import", import_file]]:
		bar.add_child(_btn(spec[0], spec[1]))
	open_menu = OptionButton.new()
	open_menu.focus_mode = Control.FOCUS_NONE
	open_menu.custom_minimum_size.x = 190
	open_menu.item_selected.connect(_on_open_selected)
	bar.add_child(open_menu)
	snap_box = CheckBox.new()
	snap_box.text = "Snap"
	snap_box.button_pressed = snap_on
	snap_box.focus_mode = Control.FOCUS_NONE
	snap_box.toggled.connect(func(v): snap_on = v)
	bar.add_child(snap_box)
	var play := _btn("▶ Playtest", playtest)
	play.add_theme_color_override("font_color", Form.GOLD)
	bar.add_child(play)
	var fill := Control.new()
	fill.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(fill)
	bar.add_child(_btn("Dialogue Editor", _go_dialogue_editor))
	bar.add_child(_btn("Model Editor", _go_model_editor))
	bar.add_child(_btn("Menu", _go_menu))

	# Left: palette
	var left := PanelContainer.new()
	left.anchor_top = 0
	left.anchor_bottom = 1
	left.offset_top = 50
	left.offset_bottom = -30
	left.offset_left = 6
	left.offset_right = 206
	ui.add_child(left)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	left.add_child(scroll)
	palette = VBoxContainer.new()
	palette.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(palette)
	_build_palette()

	# Right: inspector
	var right := PanelContainer.new()
	right.anchor_left = 1
	right.anchor_right = 1
	right.anchor_bottom = 1
	right.offset_left = -300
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

	# Bottom: status + help
	status = Label.new()
	status.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	status.offset_top = -26
	status.offset_left = 214
	status.offset_right = -306
	status.add_theme_font_size_override("font_size", 12)
	status.clip_text = true
	ui.add_child(status)


func _go_model_editor() -> void:
	if app:
		app.open_model_editor("")


func _go_dialogue_editor() -> void:
	if app:
		app.open_dialogue_editor("")


func _go_menu() -> void:
	if app:
		app.show_menu()


func _btn(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	return b


func _build_palette() -> void:
	if palette == null:
		return
	for c in palette.get_children():
		palette.remove_child(c)
		c.queue_free()
	_palette_header("Tools")
	_palette_item("", "Select / Move  (Esc)")
	_palette_header("Characters")
	_palette_item("npc", "Ogre NPC")
	_palette_header("Markers")
	_palette_item("spawn", "Spawn Point")
	_palette_header("Doors")
	for e in Prefabs.LIST:
		if e[2] == "Doors":
			_palette_item("door:" + e[0], e[1])
	for group in ["Nature", "Clutter", "Structure"]:
		_palette_header(group)
		for e in Prefabs.LIST:
			if e[2] == group:
				_palette_item("prop:" + e[0], e[1])
	_palette_header("My Models")
	if Library.models.is_empty():
		var l := Label.new()
		l.text = "  (make some in the\n   Model Editor)"
		l.add_theme_font_size_override("font_size", 12)
		palette.add_child(l)
	var ids := Library.models.keys()
	ids.sort()
	for id in ids:
		_palette_item("prop:custom:" + id, str(Library.models[id].get("name", id)))


func _palette_header(text: String) -> void:
	var l := Label.new()
	l.text = text.to_upper()
	l.add_theme_color_override("font_color", Form.GOLD)
	l.add_theme_font_size_override("font_size", 12)
	palette.add_child(l)


func _palette_item(tool_id: String, text: String) -> void:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.button_group = tool_group
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.button_pressed = tool_id == tool
	b.set_meta("tool", tool_id)
	b.pressed.connect(_set_tool.bind(tool_id))
	palette.add_child(b)


func _set_tool(tool_id: String) -> void:
	tool = tool_id
	for b in palette.get_children():
		if b is Button and b.has_meta("tool"):
			b.set_pressed_no_signal(b.get_meta("tool") == tool_id)
	if tool_id == "":
		_set_status("Select tool: click things to select, drag to move.")
	else:
		_set_status("Click the ground to place. Esc to stop placing.")


func _refresh_open_menu() -> void:
	if open_menu == null:
		return
	open_menu.clear()
	open_menu.add_item("Open level…", 0)
	var ids := Library.levels.keys()
	ids.sort()
	for k in ids.size():
		open_menu.add_item(str(Library.levels[ids[k]].get("name", ids[k])), k + 1)
		open_menu.set_item_metadata(k + 1, ids[k])
	open_menu.select(0)


func _on_open_selected(idx: int) -> void:
	if idx <= 0:
		return
	var id: String = open_menu.get_item_metadata(idx)
	if Library.levels.has(id):
		load_level(Library.levels[id])


func _set_status(text: String) -> void:
	if status:
		status.text = text + "     ·  Left: select/place/drag   Right-drag: pan   Wheel: zoom   Q/E rotate   +/- scale   PgUp/PgDn height   Del   Ctrl+D/Z/S"


# --- Inspector ---------------------------------------------------------------------

func _model_choices(include_ogre: bool) -> Array:
	var out := []
	if include_ogre:
		out.append(["ogre", "Ogre (robed)"])
	for e in Prefabs.LIST:
		out.append([e[0], e[1]])
	var ids := Library.models.keys()
	ids.sort()
	for id in ids:
		out.append(["custom:" + id, "★ " + str(Library.models[id].get("name", id))])
	return out


func _dialogue_choices() -> Array:
	var out := [["", "(use the text below)"]]
	for c in Library.dialogue_choices():
		out.append([c[0], "Tree: " + str(c[1])])
	return out


func _refresh_inspector() -> void:
	if form == null:
		return
	form.clear()
	if selected < 0 or selected >= level.objects.size():
		_level_settings()
		return
	var o: Dictionary = level.objects[selected]
	match str(o.get("type", "prop")):
		"npc":
			_npc_fields(o)
		"spawn":
			_spawn_fields(o)
		_:
			_prop_fields(o)
	form.spacer(10)
	form.buttons([["Duplicate", duplicate_selected], ["Delete", delete_selected]])


func _transform_fields(o: Dictionary) -> void:
	form.number("Rotation °", float(o.get("rot", 0)), 0, 360, 15, _on_rot_field)
	form.number("Scale", float(o.get("scale", 1)), 0.1, 20, 0.05, func(v): _set_field("scale", v, true))
	form.number("Height", float(o.pos[1]), -10, 50, 0.25, _on_height_field)


func _on_rot_field(v: float) -> void:
	_set_field("rot", v)
	var n := _sel_node()
	if n:
		n.rotation.y = deg_to_rad(v)


func _on_height_field(v: float) -> void:
	if selected < 0:
		return
	level.objects[selected].pos[1] = v
	var n := _sel_node()
	if n:
		n.position.y = v


func _on_door_target(v: String) -> void:
	_set_field("target", v)
	_set_field("target_spawn", Library.spawns_of(v)[0], false, true)


func _level_settings() -> void:
	form.header("Level")
	form.line("Name", str(level.get("name", "")), func(v): _set_level_field("name", v))
	form.note("ID: " + (str(level.id) if str(level.get("id", "")) != "" else "(set on first save)"))
	form.number("Width", float(level.get("width", 32)), 8, 200, 2, func(v): _set_level_field("width", v, true))
	form.number("Depth", float(level.get("depth", 32)), 8, 200, 2, func(v): _set_level_field("depth", v, true))
	var grounds := []
	for g in CustomArea.GROUNDS:
		grounds.append([g, g.capitalize()])
	form.choice("Ground", grounds, str(level.get("ground", "mud")), func(v): _set_level_field("ground", v, true))
	form.choice("Mood", CustomArea.ENVS, str(level.get("env", "waste")), func(v): _set_level_field("env", v, true))
	form.number("Camera zoom", float(level.get("zoom", 18)), 8, 40, 1, func(v): _set_level_field("zoom", v))
	form.spacer(8)
	form.note("Nothing selected. Pick something from the palette on the left and click the ground to place it. Click an object to select and drag it.")
	form.note("Doors: place a Door (or any object), set Action to Door, then pick where it leads. Spawn points are where doors from other levels drop the player; the game starts you at \"start\".")
	form.note("%d objects." % level.objects.size())


func _prop_fields(o: Dictionary) -> void:
	form.header("Object")
	form.line("Name", str(o.get("name", "")), func(v): _set_field("name", v))
	form.choice("Model", _model_choices(false), str(o.get("model", "")), func(v): _set_field("model", v, true))
	form.choice("Action", ACTIONS, str(o.get("action", "none")), func(v): _set_field("action", v, true, true))
	form.check("Solid", bool(o.get("solid", true)), func(v): _set_field("solid", v, true))
	_transform_fields(o)
	var action: String = o.get("action", "none")
	if action == "pickup":
		var items := [["", "New item (named below)"]]
		for id in Content.ITEMS:
			items.append([id, "Story item: " + str(Content.ITEMS[id].name)])
		form.choice("Gives", items, str(o.get("item_id", "")), func(v): _set_field("item_id", v))
		form.line("Item name", str(o.get("item_name", "")), func(v): _set_field("item_name", v))
	if action == "door":
		form.spacer(4)
		form.header("Door leads to")
		var target: String = o.get("target", "desert")
		form.choice("Level", Library.area_choices(), target, _on_door_target)
		var spawn_opts := []
		for s in Library.spawns_of(target):
			spawn_opts.append([s, s])
		form.choice("Arrive at", spawn_opts, str(o.get("target_spawn", "start")),
				func(v): _set_field("target_spawn", v))
		form.note("Save the target level first so it shows up here. Its spawn points are listed under Arrive at.")
	if action == "talk":
		form.choice("Dialogue", _dialogue_choices(), str(o.get("dialogue", "")), func(v): _set_field("dialogue", v))
		form.text_box("Says / reads", str(o.get("say", "")), func(v): _set_field("say", v))
	form.text_box("Description (examine)", str(o.get("desc", "")), func(v): _set_field("desc", v))
	_condition_fields(o)


func _condition_fields(o: Dictionary) -> void:
	form.spacer(4)
	var c = o.get("conditions", "")
	var text: String = ", ".join(c) if c is Array else str(c)
	form.line("Show only if", text, func(v): _set_field("conditions", v))
	form.note("World state: the object only exists while these are true. Comma-separated: a flag like bolg_dead, !flag for \"not\", has:item_id, quest_active:id, quest_done:id, perk:id. Leave empty to always show.")


func _npc_fields(o: Dictionary) -> void:
	form.header("NPC")
	form.line("Name", str(o.get("name", "")), func(v): _set_field("name", v))
	form.choice("Body", _model_choices(true), str(o.get("model", "ogre")), func(v): _set_field("model", v, true))
	form.color("Robe", Color(str(o.get("robe", "#6b5a48"))), func(c): _set_field("robe", "#" + c.to_html(false), true))
	form.color("Eyes", Color(str(o.get("eyes", "#ff8c33"))), func(c): _set_field("eyes", "#" + c.to_html(false), true))
	_transform_fields(o)
	form.number("Wander (m)", float(o.get("wander", 2)), 0, 20, 0.5, func(v): _set_field("wander", v))
	form.check("Calls out", bool(o.get("bark", false)), func(v): _set_field("bark", v))
	form.note("Calls out: starts talking on their own when the player comes close.")
	form.choice("Dialogue", _dialogue_choices(), str(o.get("dialogue", "")), func(v): _set_field("dialogue", v))
	form.text_box("Says", str(o.get("say", "")), func(v): _set_field("say", v))
	form.note("Psionic ogres: try purple eyes. A negative Height sinks them into the ground.")
	_condition_fields(o)


func _spawn_fields(o: Dictionary) -> void:
	form.header("Spawn Point")
	form.line("Spawn ID", str(o.get("spawn_id", "start")), func(v): _set_field("spawn_id", v))
	form.number("Rotation °", float(o.get("rot", 0)), 0, 360, 15, func(v): _set_field("rot", v))
	form.note("Doors in other levels can send the player here by this ID. The level starts the player at \"start\".")
