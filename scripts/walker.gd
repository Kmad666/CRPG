extends CharacterBody3D
## Shared movement for anything that walks (player and NPC ogres):
## follows a path of waypoints from the nav grid, turns to face travel.

const OgreModel := preload("res://scripts/ogre_model.gd")
const RADIUS := 0.75
const HEIGHT := 3.2
const GRAVITY := 20.0

var speed := 4.0
var path := PackedVector3Array()
var path_i := 0
var frozen := false
var model: Node3D
var _stuck_t := 0.0


func make_body(robe: Color, eyes: Color, custom: Node3D = null) -> void:
	collision_layer = 1
	collision_mask = 1
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = RADIUS
	cap.height = HEIGHT
	shape.shape = cap
	shape.position.y = HEIGHT / 2.0
	add_child(shape)
	model = custom if custom != null else OgreModel.build(robe, eyes)
	add_child(model)


func go(p: PackedVector3Array) -> void:
	path = p
	path_i = 0
	_stuck_t = 0.0


func stop() -> void:
	path = PackedVector3Array()
	path_i = 0


func is_moving() -> bool:
	return path_i < path.size()


func face(point: Vector3) -> void:
	var d := point - global_position
	d.y = 0
	if d.length() > 0.01:
		rotation.y = atan2(-d.x, -d.z)


func path_dir() -> Vector3:
	while path_i < path.size():
		var to := path[path_i] - global_position
		to.y = 0
		if to.length() < 0.3:
			path_i += 1
			continue
		return to.normalized()
	return Vector3.ZERO


func step(dir: Vector3, delta: float) -> void:
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= GRAVITY * delta
	move_and_slide()
	if dir == Vector3.ZERO:
		return
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-10.0 * delta))
	# Give up if pinned against something.
	var flat := get_real_velocity()
	flat.y = 0
	if flat.length() < speed * 0.2:
		_stuck_t += delta
		if _stuck_t > 0.5:
			stop()
	else:
		_stuck_t = 0.0
