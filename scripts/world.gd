extends Node3D
## Main scene: owns the camera, player, UI and the current area.
## Handles hovering, clicking, walking to things, interacting,
## area transitions, NPC barks, and quick save/load.

const PlayerScript := preload("res://scripts/player.gd")
const NavGrid := preload("res://scripts/nav_grid.gd")
const UIScript := preload("res://scripts/ui.gd")
const CustomArea := preload("res://scripts/areas/custom_area.gd")
const AREAS := {
	"desert": preload("res://scripts/areas/desert.gd"),
	"hut": preload("res://scripts/areas/hut.gd"),
}

const CAM_OFFSET := Vector3(12, 15, 12)
const CAM_FOLLOW := 6.0
const ZOOM_MIN := 8.0
const ZOOM_MAX := 30.0
## Walkers are ~0.75 m in radius; paths keep this far from obstacles.
const PAD := 0.8
## Extra distance at which you can use something.
const REACH := 1.0
const PLAYER_RADIUS := 0.75

## The app (title menu / mode switcher); null when run on its own.
var app = null
var player
var camera: Camera3D
var ui
var area = null
var nav = null
var marker: MeshInstance3D
var hovered = null
var pending := {}
var loading := false
var cam_locked := false
var _last_drag := Vector3.INF
static var _shots_started := false


func _ready() -> void:
	_setup_input()
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 18.0
	camera.near = 0.1
	camera.far = 200.0
	add_child(camera)
	camera.current = true

	player = PlayerScript.new()
	player.name = "Player"
	player.cam_yaw = atan2(CAM_OFFSET.x, CAM_OFFSET.z)
	add_child(player)

	_build_marker()
	ui = UIScript.new()
	ui.world = self
	add_child(ui)
	load_area(GameState.current_area, "start", GameState.player_pos)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots=") and not _shots_started:
			_shots_started = true
			_take_screenshots(a.substr(8))


# --- Screenshot mode (CI only: godot ... -- --shots=DIR) --------------------

func _take_screenshots(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	await _frames(90)
	_snap(dir + "/1_desert.png")
	# Close-up of the player ogre, away from Bolg.
	# Low "model viewer" angles to judge the posture.
	var p := Vector3(-1, 0, 8)
	_place(p, 6.5)
	cam_locked = true
	var hidden := []
	for c in area.get_children():
		if c is Node3D and not c is Light3D and c.name != "Ground" and c.visible:
			c.visible = false
			hidden.append(c)
	player.rotation.y = 0.0
	camera.size = 4.6
	camera.global_position = p + Vector3(9, 2.4, 0)
	camera.look_at(p + Vector3(0, 1.5, 0), Vector3.UP)
	await _frames(20)
	_snap(dir + "/2_ogre_profile.png")
	camera.global_position = p + Vector3(5, 2.6, -7.5)
	camera.look_at(p + Vector3(0, 1.5, 0), Vector3.UP)
	await _frames(20)
	_snap(dir + "/2b_ogre_front.png")
	for c in hidden:
		c.visible = true
	cam_locked = false
	camera.global_position = p + CAM_OFFSET
	camera.look_at(p, Vector3.UP)
	# Walk into Bolg's bark range: he starts the conversation.
	_place(Vector3(0, 0, 5), 12.0)
	await _frames(240)
	ui._choose(0)  # ask a question so the log has history
	await _frames(300)
	_snap(dir + "/3_bolg_dialogue.png")
	ui._end_dialogue()
	load_area("hut", "door")
	await _frames(60)
	_snap(dir + "/4_hut.png")
	# World state: trick Bolg, and he should vanish and appear buried in a dune.
	load_area("desert", "start")
	await _frames(20)
	GameState.flags["bolg_tricked"] = true
	on_dialogue_end()
	_place(Vector3(-9, 0, 9), 14.0)
	await _frames(40)
	_snap(dir + "/4b_world_state.png")
	GameState.new_game()
	if app != null:
		app.after_game_shots(dir)
	else:
		get_tree().quit()


func _place(p: Vector3, zoom: float) -> void:
	player.global_position = p
	player.stop()
	camera.size = zoom
	camera.global_position = p + CAM_OFFSET


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _snap(path: String) -> void:
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("Saved screenshot: ", path)


static func _setup_input() -> void:
	var keys := {
		"move_up": [KEY_W, KEY_UP],
		"move_down": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
	}
	for action in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)


func _build_marker() -> void:
	marker = MeshInstance3D.new()
	var ring := CylinderMesh.new()
	ring.top_radius = 0.35
	ring.bottom_radius = 0.35
	ring.height = 0.02
	ring.radial_segments = 8
	marker.mesh = ring
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.85, 0.3)
	marker.material_override = mat
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.visible = false
	add_child(marker)


# --- Areas -----------------------------------------------------------------

func load_area(area_id: String, spawn_id: String, pos = null) -> void:
	if area != null:
		remove_child(area)
		area.queue_free()
	hovered = null
	pending = {}
	nav = NavGrid.new()
	area = _make_area(area_id)
	if area == null:
		area_id = "desert"
		area = AREAS.desert.new()
	area.name = "Area"
	area.nav = nav
	add_child(area)
	area.build()
	area.sync_state()
	rebuild_nav()
	GameState.current_area = area_id

	var fallback: Vector3 = area.spawns.get("start", area.spawns.values()[0] if not area.spawns.is_empty() else Vector3.ZERO)
	var p: Vector3 = pos if pos != null else area.spawns.get(spawn_id, fallback)
	player.global_position = p
	player.velocity = Vector3.ZERO
	player.stop()
	camera.size = area.cam_size
	camera.global_position = p + CAM_OFFSET
	camera.look_at(p, Vector3.UP)
	marker.visible = false
	ui.set_area_name(area.area_name)
	loading = false


## Levels from the Level Editor ("desert", or "lvl:<id>"); falls back to the
## hand-built areas in AREAS.
func _make_area(area_id: String):
	var key := area_id.substr(4) if area_id.begins_with("lvl:") else area_id
	if Library.levels.has(key):
		var a = CustomArea.new()
		a.level = Library.levels[key]
		a.level_id = key
		return a
	if AREAS.has(area_id):
		return AREAS[area_id].new()
	return null


func rebuild_nav() -> void:
	nav.setup(area.bounds, area.get_obstacles(), PAD)


func _go_area(area_id: String, spawn_id: String) -> void:
	if loading:
		return
	loading = true
	player.stop()
	call_deferred("load_area", area_id, spawn_id, null)


# --- Frame loop ------------------------------------------------------------

func _process(delta: float) -> void:
	if area == null:
		return
	var goal: Vector3 = player.global_position + CAM_OFFSET
	if cam_locked:
		goal = camera.global_position
	elif ui.dlg_panel.visible:
		# Keep the speakers in view left of the dialogue column.
		goal += camera.global_transform.basis.x * camera.size * 0.33
	camera.global_position = camera.global_position.lerp(goal, 1.0 - exp(-CAM_FOLLOW * delta))
	if not player.is_moving():
		marker.visible = false
	_update_hover()


func _physics_process(_delta: float) -> void:
	if area == null or loading:
		return
	player.frozen = ui.is_blocking()
	if ui.is_blocking():
		return
	_update_pending()
	_check_exits()
	_check_barks()


func _update_hover() -> void:
	var mp := get_viewport().get_mouse_position()
	var it = null
	if not ui.is_blocking() and not loading:
		var hit := _ray(mp)
		if not hit.is_empty():
			it = _interactable_from(hit.collider)
	if it != hovered:
		if is_instance_valid(hovered):
			hovered.set_highlight(false)
		hovered = it
		if it != null:
			it.set_highlight(true)
	if it != null:
		var hint: String = it.alt_hint()
		ui.set_hover("%s  ·  %s" % [it.verb(), it.display_name], hint, mp)
	else:
		ui.set_hover("", "", mp)


func _update_pending() -> void:
	if pending.is_empty():
		return
	var it = pending.node
	if not is_instance_valid(it):
		pending = {}
		return
	if _in_range(it):
		var mode: String = pending.mode
		player.stop()
		pending = {}
		_interact(it, mode)
	elif not player.is_moving():
		pending = {}
		GameState.toast.emit("You can't reach that.")


func _check_exits() -> void:
	var p := Vector2(player.global_position.x, player.global_position.z)
	for ex in area.exits:
		var r: Rect2 = ex.rect
		if r.has_point(p):
			_go_area(ex.area, ex.spawn)
			return


## NPCs with "bark" start a conversation the first time you come close.
func _check_barks() -> void:
	for npc in area.npcs:
		if not is_instance_valid(npc) or not npc.data.get("bark", false):
			continue
		var flag: String = npc.id + "_greeted"
		if GameState.flags.get(flag, false):
			continue
		if _flat_dist(npc.global_position, player.global_position) < npc.data.get("bark_range", 6.0):
			GameState.flags[flag] = true
			player.stop()
			pending = {}
			start_dialogue(npc)
			return


# --- Input -----------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if area == null or loading or ui.is_blocking():
		return
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				_click(event.position, false)
			MOUSE_BUTTON_RIGHT:
				_click(event.position, true)
			MOUSE_BUTTON_WHEEL_UP:
				camera.size = clampf(camera.size - 1.0, ZOOM_MIN, ZOOM_MAX)
			MOUSE_BUTTON_WHEEL_DOWN:
				camera.size = clampf(camera.size + 1.0, ZOOM_MIN, ZOOM_MAX)
	elif event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) \
			and pending.is_empty():
		var hit := _ray(event.position)
		if hit.is_empty() or _interactable_from(hit.collider) != null:
			return
		var n: Vector3 = hit.normal
		var p: Vector3 = hit.position
		if n.y > 0.7 and p.distance_to(_last_drag) > 0.6:
			_walk_to(p)


func _click(screen_pos: Vector2, secondary: bool) -> void:
	var hit := _ray(screen_pos)
	if hit.is_empty():
		return
	var it = _interactable_from(hit.collider)
	if it != null:
		if secondary:
			if it.kind == "door" and it.data.has("toggle"):
				_approach(it, "toggle")
			else:
				_interact(it, "examine")  # examine from anywhere
		else:
			_approach(it, "primary")
		return
	if secondary:
		return
	var n: Vector3 = hit.normal
	if n.y > 0.7:
		_walk_to(hit.position)


func _walk_to(p: Vector3) -> void:
	pending = {}
	_last_drag = p
	var path: PackedVector3Array = nav.find_path(player.global_position, p)
	if path.is_empty():
		return
	player.go(path)
	marker.global_position = path[path.size() - 1] + Vector3(0, 0.03, 0)
	marker.visible = true


func _approach(it, mode: String) -> void:
	pending = {"node": it, "mode": mode}
	marker.visible = false
	if not _in_range(it):
		player.go(nav.find_path(player.global_position, it.global_position))


func _in_range(it) -> bool:
	return _flat_dist(it.global_position, player.global_position) \
			<= it.radius + PLAYER_RADIUS + REACH


func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


# --- Interaction -----------------------------------------------------------

func _interact(it, mode := "") -> void:
	if mode == "":
		mode = pending.get("mode", "primary")
	if mode == "examine" or it.kind == "examine":
		ui.show_text(it.display_name, it.data.get("desc", "Nothing worth noting."))
		return
	player.face(it.global_position)
	if mode == "toggle":
		if area.toggle_door(it):
			rebuild_nav()
		return
	match it.kind:
		"pickup":
			GameState.flags["taken:" + it.id] = true
			GameState.give_item(it.data.item)
			if hovered == it:
				hovered = null
			it.queue_free()
		"talk":
			start_dialogue(it)
		"use":
			if it.data.has("dialogue"):
				start_dialogue(it)
			else:
				ui.show_text(it.display_name, it.data.get("desc", ""))
		"door":
			if it.data.has("area"):
				_go_area(it.data.area, it.data.spawn)
			elif not it.is_open:
				if area.toggle_door(it):
					rebuild_nav()
			else:
				_walk_to(it.data.exit_point)


func start_dialogue(actor) -> void:
	player.stop()
	player.face(actor.global_position)
	if actor.has_method("bury_at"):
		actor.stop()
		actor.face(player.global_position)
	ui.start_dialogue(actor.data.dialogue, actor)


## Called by the UI when a conversation closes.
func on_dialogue_end() -> void:
	area.sync_state()
	rebuild_nav()


# --- Physics helpers -------------------------------------------------------

func _ray(screen_pos: Vector2) -> Dictionary:
	var from := camera.project_ray_origin(screen_pos)
	var to := from + camera.project_ray_normal(screen_pos) * 300.0
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collision_mask = 3
	var skip: Array[RID] = [player.get_rid()]
	q.exclude = skip
	return get_world_3d().direct_space_state.intersect_ray(q)


func _interactable_from(node):
	var n = node
	while n != null and n != area:
		if n.is_in_group("interactable"):
			return n
		n = n.get_parent()
	return null


# --- Save / load -----------------------------------------------------------

func quick_save() -> void:
	if ui.is_blocking() or loading:
		return
	if GameState.save_game(player.global_position):
		GameState.toast.emit("Game saved.")
	else:
		GameState.toast.emit("Save failed.")


func quick_load() -> void:
	if ui.is_blocking() or loading:
		return
	if GameState.load_game():
		ui.close_panels()
		load_area(GameState.current_area, "", GameState.player_pos)
		GameState.toast.emit("Game loaded.")
	else:
		GameState.toast.emit("No save found.")
