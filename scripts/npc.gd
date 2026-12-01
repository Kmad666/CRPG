extends "res://scripts/walker.gd"
## A simple NPC ogre: stands around, wanders near home, can be talked to,
## and can start a conversation itself when the player comes close ("bark").

const LP := preload("res://scripts/lowpoly.gd")

var id := ""
var display_name := ""
var kind := "talk"
var data := {}
var radius := 0.9
var robe := Color(0.4, 0.36, 0.3)
var eyes := Color(1.0, 0.55, 0.2)
## Optional body from the Model Editor (replaces the ogre).
var custom_visual: Node3D = null
var home := Vector3.ZERO
var wander_radius := 2.5
var nav = null
var buried := false
var _wait := 2.0


func setup(p_id: String, p_name: String, p_robe: Color, p_data: Dictionary) -> void:
	id = p_id
	display_name = p_name
	robe = p_robe
	data = p_data
	add_to_group("interactable")


func _ready() -> void:
	speed = 1.8
	make_body(robe, eyes, custom_visual)
	home = global_position


func verb() -> String:
	return "Talk"


func alt_hint() -> String:
	return ""


func set_highlight(on: bool) -> void:
	LP.highlight(self, on)


## Sinks the model into the sand (used by a world-state flag).
func bury_at(pos: Vector3) -> void:
	stop()
	global_position = pos
	home = pos
	wander_radius = 0.0
	buried = true
	model.position.y = -1.4


func _physics_process(delta: float) -> void:
	if GameState.in_dialogue or wander_radius <= 0.0 or nav == null:
		step(Vector3.ZERO, delta)
		return
	if not is_moving():
		_wait -= delta
		if _wait <= 0.0:
			_wait = randf_range(2.5, 6.0)
			var off := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * wander_radius
			go(nav.find_path(global_position, home + off))
	step(path_dir(), delta)
