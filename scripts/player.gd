extends CharacterBody3D
## The player character: click-to-move (classic CRPG) plus WASD.
## Placeholder art: a capsule with a yellow "visor" showing which way it faces.

const SPEED := 4.0
const TURN_SPEED := 12.0
const GRAVITY := 20.0
const ARRIVE_DIST := 0.15

var target := Vector3.ZERO
var has_target := false
## Set by main.gd so WASD moves relative to the screen, not the world.
var cam_yaw := 0.0


func _ready() -> void:
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.8
	shape.shape = cap
	shape.position.y = 0.9
	add_child(shape)

	var body := MeshInstance3D.new()
	var body_mesh := CapsuleMesh.new()
	body_mesh.radius = 0.35
	body_mesh.height = 1.8
	body.mesh = body_mesh
	body.position.y = 0.9
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.25, 0.45, 0.75)
	body.material_override = body_mat
	add_child(body)

	var visor := MeshInstance3D.new()
	var visor_mesh := BoxMesh.new()
	visor_mesh.size = Vector3(0.4, 0.15, 0.2)
	visor.mesh = visor_mesh
	visor.position = Vector3(0, 1.45, -0.3)
	var visor_mat := StandardMaterial3D.new()
	visor_mat.albedo_color = Color(0.95, 0.8, 0.3)
	visor.material_override = visor_mat
	add_child(visor)


func set_target(point: Vector3) -> void:
	target = Vector3(point.x, global_position.y, point.z)
	has_target = true


func _physics_process(delta: float) -> void:
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var dir := Vector3.ZERO

	if input != Vector2.ZERO:
		has_target = false
		dir = Vector3(input.x, 0, input.y).rotated(Vector3.UP, cam_yaw).normalized()
	elif has_target:
		var to_target := target - global_position
		to_target.y = 0
		if to_target.length() < ARRIVE_DIST:
			has_target = false
		else:
			dir = to_target.normalized()

	velocity.x = dir.x * SPEED
	velocity.z = dir.z * SPEED
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= GRAVITY * delta

	move_and_slide()

	# Give up on a click target if we're pinned against furniture/walls.
	if has_target and get_slide_collision_count() > 0:
		var flat := get_real_velocity()
		flat.y = 0
		if flat.length() < 0.2:
			has_target = false

	if dir != Vector3.ZERO:
		var yaw := atan2(-dir.x, -dir.z)
		rotation.y = lerp_angle(rotation.y, yaw, 1.0 - exp(-TURN_SPEED * delta))
