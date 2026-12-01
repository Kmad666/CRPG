extends "res://scripts/walker.gd"
## The player's ogre. Click-to-move via the nav grid, or WASD.

const ROBE := Color(0.55, 0.3, 0.18)
const EYES := Color(1.0, 0.6, 0.2)

## Set by world.gd so WASD moves relative to the screen.
var cam_yaw := 0.0


func _ready() -> void:
	speed = 4.5
	make_body(ROBE, EYES)


func _physics_process(delta: float) -> void:
	if frozen:
		step(Vector3.ZERO, delta)
		return
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var dir := Vector3.ZERO
	if input != Vector2.ZERO:
		stop()
		dir = Vector3(input.x, 0, input.y).rotated(Vector3.UP, cam_yaw).normalized()
	else:
		dir = path_dir()
	step(dir, delta)
