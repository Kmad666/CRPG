extends Node3D
## Test room for the CRPG prototype.
## Builds a small cutaway room (Fallout-style diorama), an isometric
## orthographic camera, and the player. Everything is placeholder boxes.

const PlayerScript := preload("res://scripts/player.gd")

const ROOM_W := 14.0
const ROOM_D := 10.0
const WALL_H := 3.0
const WALL_T := 0.3
const CUTAWAY_H := 0.4
const DOOR_W := 1.6
const DOOR_H := 2.2
const CAM_OFFSET := Vector3(9, 11, 9)
const CAM_FOLLOW := 6.0
const ZOOM_MIN := 6.0
const ZOOM_MAX := 22.0

const COL_FLOOR := Color(0.33, 0.29, 0.24)
const COL_WALL := Color(0.55, 0.52, 0.45)
const COL_WOOD := Color(0.42, 0.28, 0.16)
const COL_CRATE := Color(0.55, 0.42, 0.22)
const COL_METAL := Color(0.35, 0.38, 0.4)
const COL_CLOTH := Color(0.45, 0.2, 0.18)
const COL_SCREEN := Color(0.2, 1.0, 0.35)

var player
var camera: Camera3D
var marker: MeshInstance3D


func _ready() -> void:
	_setup_input()
	_build_environment()
	_build_room()
	_spawn_player()
	_setup_camera()
	_build_marker()
	_build_hud()


func _setup_input() -> void:
	var keys := {
		"move_up": [KEY_W, KEY_UP],
		"move_down": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
	}
	for action in keys:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for key in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.05, 0.06)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.5, 0.45)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_env := WorldEnvironment.new()
	world_env.environment = env
	add_child(world_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 35, 0)
	sun.light_energy = 0.5
	sun.shadow_enabled = true
	add_child(sun)

	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 2.6, 0)
	lamp.light_color = Color(1.0, 0.8, 0.55)
	lamp.light_energy = 1.5
	lamp.omni_range = 10.0
	lamp.shadow_enabled = true
	add_child(lamp)


func _build_room() -> void:
	var hw := ROOM_W / 2.0
	var hd := ROOM_D / 2.0
	_box("Floor", Vector3(ROOM_W, 0.2, ROOM_D), Vector3(0, -0.1, 0), COL_FLOOR)

	# Far walls (full height). North wall has a doorway.
	var seg := (ROOM_W - DOOR_W) / 2.0
	_box("WallNorthLeft", Vector3(seg, WALL_H, WALL_T), Vector3(-hw + seg / 2.0, WALL_H / 2.0, -hd), COL_WALL)
	_box("WallNorthRight", Vector3(seg, WALL_H, WALL_T), Vector3(hw - seg / 2.0, WALL_H / 2.0, -hd), COL_WALL)
	_box("Lintel", Vector3(DOOR_W, WALL_H - DOOR_H, WALL_T), Vector3(0, DOOR_H + (WALL_H - DOOR_H) / 2.0, -hd), COL_WALL)
	_box("Door", Vector3(DOOR_W, DOOR_H, 0.1), Vector3(0, DOOR_H / 2.0, -hd - 0.05), COL_WOOD)
	_box("WallWest", Vector3(WALL_T, WALL_H, ROOM_D), Vector3(-hw, WALL_H / 2.0, 0), COL_WALL)

	# Near walls cut down low so the camera can see in (the classic diorama look).
	var low := COL_WALL.darkened(0.2)
	_box("WallSouth", Vector3(ROOM_W + WALL_T, CUTAWAY_H, WALL_T), Vector3(0, CUTAWAY_H / 2.0, hd), low)
	_box("WallEast", Vector3(WALL_T, CUTAWAY_H, ROOM_D), Vector3(hw, CUTAWAY_H / 2.0, 0), low)

	# Props
	_box("Table", Vector3(2.0, 0.8, 1.1), Vector3(-2, 0.4, -1), COL_WOOD)
	_box("CrateBig", Vector3(0.9, 0.9, 0.9), Vector3(5.5, 0.45, -3.8), COL_CRATE)
	_box("CrateSmall", Vector3(0.6, 0.6, 0.6), Vector3(5.6, 1.2, -3.8), COL_CRATE)
	_box("Bed", Vector3(1.2, 0.5, 2.4), Vector3(-6, 0.25, 2.8), COL_CLOTH)
	_box("Locker", Vector3(0.8, 2.0, 0.6), Vector3(-6.4, 1.0, -3.5), COL_METAL)
	_box("TerminalDesk", Vector3(1.6, 0.8, 0.8), Vector3(3, 0.4, -4.3), COL_METAL)
	_box("TerminalScreen", Vector3(0.9, 0.6, 0.1), Vector3(3, 1.15, -4.5), COL_SCREEN, true)


func _box(box_name: String, size: Vector3, pos: Vector3, color: Color, glow := false) -> CSGBox3D:
	var box := CSGBox3D.new()
	box.name = box_name
	box.size = size
	box.position = pos
	box.use_collision = true
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if glow:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 1.5
	box.material = mat
	add_child(box)
	return box


func _spawn_player() -> void:
	player = PlayerScript.new()
	player.name = "Player"
	player.position = Vector3(0, 0.05, 2)
	player.cam_yaw = atan2(CAM_OFFSET.x, CAM_OFFSET.z)
	add_child(player)


func _setup_camera() -> void:
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 12.0
	camera.near = 0.1
	camera.far = 100.0
	add_child(camera)
	camera.global_position = player.global_position + CAM_OFFSET
	camera.look_at(player.global_position, Vector3.UP)
	camera.current = true


func _build_marker() -> void:
	marker = MeshInstance3D.new()
	var ring := CylinderMesh.new()
	ring.top_radius = 0.25
	ring.bottom_radius = 0.25
	ring.height = 0.02
	marker.mesh = ring
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.85, 0.3)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.85, 0.3)
	marker.material_override = mat
	marker.visible = false
	add_child(marker)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var label := Label.new()
	label.text = "CRPG prototype — Room 01\nClick (or hold) to walk · WASD / arrows · Scroll to zoom"
	label.position = Vector2(16, 12)
	label.add_theme_color_override("font_color", Color(0.9, 0.85, 0.7))
	layer.add_child(label)


func _process(delta: float) -> void:
	var goal: Vector3 = player.global_position + CAM_OFFSET
	camera.global_position = camera.global_position.lerp(goal, 1.0 - exp(-CAM_FOLLOW * delta))
	if not player.has_target:
		marker.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				_click_move(event.position)
			MOUSE_BUTTON_WHEEL_UP:
				camera.size = clampf(camera.size - 1.0, ZOOM_MIN, ZOOM_MAX)
			MOUSE_BUTTON_WHEEL_DOWN:
				camera.size = clampf(camera.size + 1.0, ZOOM_MIN, ZOOM_MAX)
	elif event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		_click_move(event.position)


func _click_move(screen_pos: Vector2) -> void:
	var from := camera.project_ray_origin(screen_pos)
	var to := from + camera.project_ray_normal(screen_pos) * 200.0
	var query := PhysicsRayQueryParameters3D.create(from, to)
	query.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return
	var normal: Vector3 = hit["normal"]
	if normal.y < 0.7:
		return  # clicked a wall side, ignore
	var point: Vector3 = hit["position"]
	player.set_target(point)
	marker.position = point + Vector3(0, 0.02, 0)
	marker.visible = true
