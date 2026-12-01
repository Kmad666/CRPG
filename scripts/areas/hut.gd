extends "res://scripts/areas/area_base.gd"
## Inside the player's hut: a cutaway room. Far walls are full height,
## near walls cut low so the camera can see in. A real door that opens
## and closes; walk through it to leave.

const W := 12.0
const D := 9.0
const WALL_H := 3.4
const WALL_T := 0.3
const LOW_H := 0.45
const DOOR_W := 2.6
const DOOR_H := 2.8
const FLOOR := Color(0.3, 0.24, 0.18)
const WALL := Color(0.4, 0.3, 0.21)
const HIDE := Color(0.45, 0.33, 0.22)

var door = null
var door_rect := Rect2()
var fire: OmniLight3D
var _t := 0.0


func build() -> void:
	area_name = "Your Hut"
	bounds = Rect2(-7, -7, 14, 12)
	cam_size = 14.0
	spawns = {"door": Vector3(0, 0, -2.7), "start": Vector3(0, 0, 1)}

	set_environment(Color(0.03, 0.025, 0.02), Color(0.4, 0.32, 0.25), 0.45)
	add_sun(Vector3(-60, 30, 0), Color(1.0, 0.85, 0.6), 0.3)
	_shell()
	_door()
	_props()
	add_exit(Rect2(-1.3, -7.0, 2.6, 1.6), "desert", "hut_door")


func _shell() -> void:
	var hw := W / 2.0
	var hd := D / 2.0
	add_ground(Vector2(W, D))
	add_ground(Vector2(DOOR_W, 2.5), Vector2(0, -hd - 1.25))
	LP.part(self, LP.box(Vector3(W, 0.2, D)), LP.mat(FLOOR), Vector3(0, -0.1, 0))
	LP.part(self, LP.box(Vector3(DOOR_W, 0.2, 2.5)), LP.mat(Color(0.7, 0.58, 0.36)),
			Vector3(0, -0.1, -hd - 1.25))
	# Nothing but poison air outside the door path.
	block(Vector2(-4.15, -hd - 1.25), Vector2(5.7, 2.5))
	block(Vector2(4.15, -hd - 1.25), Vector2(5.7, 2.5))

	var wall := LP.mat(WALL)
	var low := LP.mat(WALL.darkened(0.25))
	var seg := (W - DOOR_W) / 2.0
	for s in [-1, 1]:
		var cx: float = s * (hw - seg / 2.0)
		LP.part(self, LP.box(Vector3(seg, WALL_H, WALL_T)), wall, Vector3(cx, WALL_H / 2.0, -hd))
		blocker(Vector3(cx, WALL_H / 2.0, -hd), Vector3(seg, WALL_H, WALL_T))
	LP.part(self, LP.box(Vector3(DOOR_W, WALL_H - DOOR_H, WALL_T)), wall,
			Vector3(0, DOOR_H + (WALL_H - DOOR_H) / 2.0, -hd))
	LP.part(self, LP.box(Vector3(WALL_T, WALL_H, D)), wall, Vector3(-hw, WALL_H / 2.0, 0))
	blocker(Vector3(-hw, WALL_H / 2.0, 0), Vector3(WALL_T, WALL_H, D))
	# Cutaway near walls
	LP.part(self, LP.box(Vector3(W + WALL_T, LOW_H, WALL_T)), low, Vector3(0, LOW_H / 2.0, hd))
	blocker(Vector3(0, LOW_H / 2.0, hd), Vector3(W + WALL_T, LOW_H, WALL_T))
	LP.part(self, LP.box(Vector3(WALL_T, LOW_H, D)), low, Vector3(hw, LOW_H / 2.0, 0))
	blocker(Vector3(hw, LOW_H / 2.0, 0), Vector3(WALL_T, LOW_H, D))
	# Bone posts in the corners
	var bone := LP.mat(Color(0.84, 0.79, 0.66))
	LP.part(self, LP.cyl(0.12, 0.16, WALL_H + 0.4, 5), bone, Vector3(-hw, (WALL_H + 0.4) / 2.0, -hd))


func _door() -> void:
	var z := -D / 2.0
	door = add_interactable("hut_door", "Door", "door", Vector3(0, 0, z),
			Vector3(DOOR_W, DOOR_H, 0.4), {"toggle": true, "exit_point": Vector3(0, 0, -6.2),
			"desc": "Planks of bleached wood lashed with rope."}, false)
	door_rect = Rect2(-DOOR_W / 2.0, z - 0.2, DOOR_W, 0.4)
	var hinge := Node3D.new()
	hinge.name = "Hinge"
	hinge.position = Vector3(-DOOR_W / 2.0, 0, 0)
	door.add_child(hinge)
	var wood := LP.mat(Color(0.58, 0.5, 0.38))
	LP.part(hinge, LP.box(Vector3(DOOR_W - 0.1, DOOR_H - 0.05, 0.14)), wood,
			Vector3(DOOR_W / 2.0, DOOR_H / 2.0, 0))
	for k in 2:
		LP.part(hinge, LP.box(Vector3(DOOR_W - 0.2, 0.12, 0.18)), LP.mat(Color(0.62, 0.52, 0.32)),
				Vector3(DOOR_W / 2.0, 0.7 + k * 1.4, 0))
	_set_door(not GameState.flags.get("hut_door_closed", false))


func _set_door(open: bool) -> void:
	door.is_open = open
	door.set_solid(not open)
	door.get_node("Hinge").rotation_degrees.y = 100.0 if open else 0.0


func get_obstacles() -> Array:
	if door != null and not door.is_open:
		return obstacles + [door_rect]
	return obstacles


func toggle_door(d) -> bool:
	if d != door:
		return false
	var open: bool = not door.is_open
	GameState.flags["hut_door_closed"] = not open
	_set_door(open)
	return true


func _props() -> void:
	# The Listening Stone: every hut has one. The Masters hear through it.
	var stone := add_interactable("listening_stone", "The Listening Stone", "use",
			Vector3(-3.5, 0, -3.2), Vector3(1.4, 3.2, 0.8),
			{"dialogue": "stone", "desc": "A slab of black glass taller than you. The Masters gave one to every hut. It listens."})
	LP.part(stone, LP.box(Vector3(1.2, 3.0, 0.5)), LP.mat(Color(0.05, 0.04, 0.07)),
			Vector3(0, 1.5, 0), Vector3(0, 0, 2))
	var vein := LP.mat(Color(0.7, 0.35, 1.0), 2.5, true)
	LP.part(stone, LP.box(Vector3(0.06, 1.8, 0.52)), vein, Vector3(-0.2, 1.6, 0), Vector3(0, 0, 9),
			Vector3.ONE, false)
	LP.part(stone, LP.box(Vector3(0.05, 1.1, 0.52)), vein, Vector3(0.25, 1.9, 0), Vector3(0, 0, -14),
			Vector3.ONE, false)
	add_lamp(Vector3(-3.5, 2.0, -2.3), Color(0.7, 0.4, 1.0), 1.0, 4.5)

	# Fire pit
	var pit := add_interactable("fire_pit", "Fire Pit", "examine", Vector3(1.5, 0, 0.8),
			Vector3(1.6, 0.5, 1.6), {"desc": "Coals of dung and old bone. Ogres don't need the warmth. They like the light."})
	for k in 7:
		var a := k * TAU / 7.0
		LP.part(pit, LP.ball(0.22, 5, 3), LP.mat(Color(0.4, 0.37, 0.33)),
				Vector3(cos(a) * 0.65, 0.12, sin(a) * 0.65), Vector3(0, k * 40.0, 0))
	LP.part(pit, LP.cyl(0.45, 0.5, 0.15, 7), LP.mat(Color(1.0, 0.45, 0.12), 2.5, true),
			Vector3(0, 0.08, 0), Vector3.ZERO, Vector3.ONE, false)
	fire = add_lamp(Vector3(1.5, 1.3, 0.8), Color(1.0, 0.6, 0.3), 2.2, 9.0)

	# Bedroll
	var bed := add_interactable("bedroll", "Bedroll", "examine", Vector3(4, 0, 2.6),
			Vector3(1.6, 0.3, 2.8), {"desc": "Hides stitched over sand. It smells like you."})
	LP.part(bed, LP.box(Vector3(1.5, 0.2, 2.7)), LP.mat(HIDE), Vector3(0, 0.1, 0))
	LP.part(bed, LP.box(Vector3(1.2, 0.25, 0.6)), LP.mat(HIDE.darkened(0.3)), Vector3(0, 0.2, -1.0))

	# Robe pegs
	var rack := add_interactable("robe_pegs", "Spare Robe", "examine", Vector3(-5.5, 0, 1.2),
			Vector3(0.6, 3.0, 1.6), {"desc": "Your spare robe. Every ogre owns two: one to wear, one to be buried in."})
	LP.part(rack, LP.cyl(0.55, 0.75, 2.3, 7), LP.mat(Color(0.55, 0.3, 0.18).darkened(0.2)),
			Vector3(0, 1.3, 0), Vector3.ZERO, Vector3(0.5, 1, 1))

	# Water
	if not GameState.flags.get("taken:brine_skin", false):
		var skin := add_interactable("brine_skin", "Brine-Skin", "pickup", Vector3(4.5, 0, -3.5),
				Vector3(1.0, 0.6, 1.0), {"item": "brine_skin",
				"desc": "A bulging skin of bitter water hanging from a bone hook."}, false)
		LP.part(skin, LP.ball(0.32, 6, 3), LP.mat(Color(0.5, 0.36, 0.25)), Vector3(0, 0.3, 0),
				Vector3.ZERO, Vector3(1, 1.3, 0.8))


func _process(delta: float) -> void:
	_t += delta
	if fire:
		fire.light_energy = 2.1 + sin(_t * 11.0) * 0.12 + sin(_t * 23.0) * 0.08
