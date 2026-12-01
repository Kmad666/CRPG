extends RefCounted
## Built-in props for the Level Editor palette. Each builds a low-poly
## visual whose origin sits on the ground at its centre. Collision boxes
## are worked out automatically from the visual's bounds.

const LP := preload("res://scripts/lowpoly.gd")

## [id, display name, palette group]
const LIST := [
	["rock", "Rock", "Nature"],
	["boulder", "Boulder", "Nature"],
	["dead_tree", "Dead Tree", "Nature"],
	["puddle", "Sludge Pool", "Nature"],
	["bones", "Bone Pile", "Nature"],
	["ribcage", "Ribcage", "Nature"],
	["crate", "Crate", "Clutter"],
	["barrel", "Barrel", "Clutter"],
	["fire_pit", "Fire Pit", "Clutter"],
	["bedroll", "Bedroll", "Clutter"],
	["listening_stone", "Listening Stone", "Clutter"],
	["relic", "Glinting Relic", "Clutter"],
	["rope_belt", "Dropped Rope Belt", "Clutter"],
	["wall", "Wall (4 m)", "Structure"],
	["wall_low", "Low Wall (4 m)", "Structure"],
	["pillar", "Broken Pillar", "Structure"],
	["tent", "Hide Tent", "Structure"],
	["fence", "Fence (3 m)", "Structure"],
	["door_frame", "Door", "Doors"],
	["hut_flap", "Tent Flap", "Doors"],
	["hide_flap", "Hide Flap (for tents)", "Doors"],
	["portal", "Exit Marker", "Doors"],
]
const NOT_SOLID := ["puddle", "portal", "relic", "bones", "rope_belt", "hide_flap"]

const STONE := Color(0.3, 0.28, 0.25)
const WOOD := Color(0.42, 0.32, 0.22)
const DEAD_WOOD := Color(0.17, 0.15, 0.13)
const BONE := Color(0.6, 0.56, 0.47)
const HIDE := Color(0.3, 0.23, 0.17)
const WALL := Color(0.4, 0.3, 0.21)
const CONCRETE := Color(0.38, 0.37, 0.34)
const RUST := Color(0.4, 0.2, 0.1)
const ROPE := Color(0.62, 0.52, 0.32)

static var _sludge: StandardMaterial3D


static func display_name(id: String) -> String:
	for e in LIST:
		if e[0] == id:
			return e[1]
	return id


static func default_solid(id: String) -> bool:
	return not NOT_SOLID.has(id)


static func build(id: String) -> Node3D:
	var n := Node3D.new()
	n.name = id
	match id:
		"rock":
			LP.part(n, LP.ball(0.9, 6, 3), LP.mat(STONE), Vector3(0, 0.38, 0),
					Vector3(0, 20, 0), Vector3(1.2, 0.8, 1.0))
		"boulder":
			LP.part(n, LP.ball(1.6, 7, 4), LP.mat(STONE.darkened(0.1)), Vector3(0, 0.9, 0),
					Vector3(0, 35, 8), Vector3(1.1, 0.75, 1.0))
		"dead_tree":
			var wood := LP.mat(DEAD_WOOD)
			LP.part(n, LP.cyl(0.08, 0.28, 4.2, 5), wood, Vector3(0, 2.0, 0), Vector3(9, 0, 0))
			for k in 3:
				LP.part(n, LP.cyl(0.03, 0.09, 1.6 - k * 0.3, 4), wood, Vector3(0, 2.4 + k * 0.6, 0),
						Vector3(55 - k * 10, k * 115.0, 0), Vector3.ONE, false)
		"puddle":
			LP.part(n, LP.cyl(1.0, 1.0, 0.02, 7), _sludge_mat(), Vector3(0, 0.01, 0),
					Vector3.ZERO, Vector3(2.0, 1, 1.3), false)
			LP.part(n, LP.cyl(1.0, 1.0, 0.015, 7), LP.mat(Color(0.14, 0.12, 0.09)),
					Vector3(0, 0.003, 0), Vector3(0, 20, 0), Vector3(2.7, 1, 1.8), false)
		"bones":
			var bone := LP.mat(BONE)
			for k in 5:
				LP.part(n, LP.cyl(0.05, 0.07, 0.9, 4), bone,
						Vector3(-0.5 + k * 0.25, 0.06, (k % 2) * 0.3 - 0.15),
						Vector3(90, k * 37.0, 0), Vector3.ONE, false)
			LP.part(n, LP.ball(0.22, 6, 3), bone, Vector3(0.3, 0.15, 0.25))
		"ribcage":
			var bone := LP.mat(BONE)
			LP.part(n, LP.box(Vector3(3.6, 0.25, 0.3)), bone, Vector3(0, 0.15, 0))
			for i in 4:
				var h := 1.6 - i * 0.18
				for s in [-1, 1]:
					LP.part(n, LP.cyl(0.05, 0.08, h, 5), bone, Vector3(-1.3 + i * 0.85, h * 0.45, 0.45 * s),
							Vector3(-24 * s, 0, 0))
		"crate":
			LP.part(n, LP.box(Vector3(1, 1, 1)), LP.mat(WOOD), Vector3(0, 0.5, 0))
			for y in [0.15, 0.85]:
				LP.part(n, LP.box(Vector3(1.04, 0.12, 1.04)), LP.mat(WOOD.darkened(0.35)),
						Vector3(0, y, 0), Vector3.ZERO, Vector3.ONE, false)
		"barrel":
			LP.part(n, LP.cyl(0.4, 0.42, 1.1, 8), LP.mat(RUST), Vector3(0, 0.55, 0))
			for y in [0.25, 0.85]:
				LP.part(n, LP.torus(0.4, 0.46, 8, 3), LP.mat(RUST.darkened(0.4)), Vector3(0, y, 0),
						Vector3.ZERO, Vector3.ONE, false)
		"fire_pit":
			for k in 7:
				var a := k * TAU / 7.0
				LP.part(n, LP.ball(0.22, 5, 3), LP.mat(Color(0.4, 0.37, 0.33)),
						Vector3(cos(a) * 0.65, 0.12, sin(a) * 0.65), Vector3(0, k * 40.0, 0))
			LP.part(n, LP.cyl(0.45, 0.5, 0.15, 7), LP.mat(Color(1.0, 0.45, 0.12), 2.5, true),
					Vector3(0, 0.08, 0), Vector3.ZERO, Vector3.ONE, false)
			var l := OmniLight3D.new()
			l.position = Vector3(0, 1.3, 0)
			l.light_color = Color(1.0, 0.6, 0.3)
			l.light_energy = 2.0
			l.omni_range = 8.0
			n.add_child(l)
		"bedroll":
			LP.part(n, LP.box(Vector3(1.5, 0.2, 2.7)), LP.mat(HIDE), Vector3(0, 0.1, 0))
			LP.part(n, LP.box(Vector3(1.2, 0.25, 0.6)), LP.mat(HIDE.darkened(0.3)), Vector3(0, 0.2, -1.0))
		"listening_stone":
			LP.part(n, LP.box(Vector3(1.2, 3.0, 0.5)), LP.mat(Color(0.05, 0.04, 0.07)),
					Vector3(0, 1.5, 0), Vector3(0, 0, 2))
			var vein := LP.mat(Color(0.7, 0.35, 1.0), 2.5, true)
			LP.part(n, LP.box(Vector3(0.06, 1.8, 0.52)), vein, Vector3(-0.2, 1.6, 0), Vector3(0, 0, 9),
					Vector3.ONE, false)
			LP.part(n, LP.box(Vector3(0.05, 1.1, 0.52)), vein, Vector3(0.25, 1.9, 0), Vector3(0, 0, -14),
					Vector3.ONE, false)
			var l := OmniLight3D.new()
			l.position = Vector3(0, 2.0, 0.9)
			l.light_color = Color(0.7, 0.4, 1.0)
			l.light_energy = 1.0
			l.omni_range = 4.5
			n.add_child(l)
		"relic":
			LP.part(n, LP.ball(0.5, 6, 3), LP.mat(Color(0.2, 0.17, 0.13)), Vector3.ZERO,
					Vector3.ZERO, Vector3(1.4, 0.35, 1.2))
			LP.part(n, LP.cyl(0.24, 0.24, 0.14, 8), LP.mat(Color(0.08, 0.08, 0.09)),
					Vector3(0, 0.18, 0), Vector3(25, 0, 0))
			LP.part(n, LP.cyl(0.17, 0.17, 0.16, 8), LP.mat(Color(0.55, 0.85, 1.0), 1.8),
					Vector3(0, 0.19, 0), Vector3(25, 0, 0))
		"rope_belt":
			LP.part(n, LP.cyl(0.9, 0.9, 0.02, 8), LP.mat(Color(0.25, 0.14, 0.09)),
					Vector3(0, 0.02, 0), Vector3.ZERO, Vector3.ONE, false)
			LP.part(n, LP.torus(0.45, 0.55, 10, 4), LP.mat(ROPE), Vector3(0, 0.06, 0),
					Vector3.ZERO, Vector3(1, 1, 0.7), false)
		"wall":
			LP.part(n, LP.box(Vector3(4, 3.2, 0.3)), LP.mat(WALL), Vector3(0, 1.6, 0))
		"wall_low":
			LP.part(n, LP.box(Vector3(4, 0.6, 0.3)), LP.mat(WALL.darkened(0.2)), Vector3(0, 0.3, 0))
		"pillar":
			LP.part(n, LP.box(Vector3(1.3, 6.0, 1.3)), LP.mat(CONCRETE), Vector3(0, 3.0, 0), Vector3(0, 0, 6))
			LP.part(n, LP.box(Vector3(4.0, 0.7, 2.4)), LP.mat(CONCRETE), Vector3(1.0, 6.1, 0),
					Vector3(0, 10, -12))
			for k in 3:
				LP.part(n, LP.cyl(0.04, 0.04, 1.4, 4), LP.mat(RUST), Vector3(-0.3 + k * 0.3, 6.6, 0.3),
						Vector3(10 * k - 10, 0, 15), Vector3.ONE, false)
			LP.part(n, LP.box(Vector3(2.2, 1.0, 0.12)), LP.mat(Color(0.12, 0.36, 0.2)),
					Vector3(0.3, 3.6, 0.72), Vector3(0, 0, -8))
			LP.part(n, LP.box(Vector3(1.6, 0.1, 0.13)), LP.mat(Color(0.85, 0.85, 0.8)),
					Vector3(0.3, 3.65, 0.73), Vector3(0, 0, -8), Vector3.ONE, false)
		"hide_flap":
			LP.part(n, LP.box(Vector3(1.5, 2.6, 0.1)), LP.mat(HIDE.darkened(0.45)),
					Vector3(0, 1.06, -0.4), Vector3(-35.5, 0, 0))
		"tent":
			LP.part(n, LP.cyl(0.15, 3.0, 4.2, 7), LP.mat(HIDE), Vector3(0, 2.1, 0))
			for k in 3:
				LP.part(n, LP.cyl(0.06, 0.06, 1.4, 4), LP.mat(DEAD_WOOD), Vector3(0, 4.4, 0),
						Vector3(14, k * 120.0, 0), Vector3.ONE, false)
		"fence":
			for x in [-1.5, 0.0, 1.5]:
				LP.part(n, LP.cyl(0.08, 0.1, 1.5, 5), LP.mat(DEAD_WOOD), Vector3(x, 0.75, 0))
			for y in [0.5, 1.1]:
				LP.part(n, LP.box(Vector3(3.2, 0.1, 0.08)), LP.mat(DEAD_WOOD.lightened(0.1)),
						Vector3(0, y, 0), Vector3(0, 0, 3 - y * 4), Vector3.ONE, false)
		"door_frame":
			var frame := LP.mat(DEAD_WOOD)
			for s in [-1, 1]:
				LP.part(n, LP.box(Vector3(0.3, 3.3, 0.35)), frame, Vector3(1.45 * s, 1.65, 0))
			LP.part(n, LP.box(Vector3(3.3, 0.35, 0.4)), frame, Vector3(0, 3.35, 0))
			LP.part(n, LP.box(Vector3(2.6, 3.0, 0.14)), LP.mat(Color(0.58, 0.5, 0.38)), Vector3(0, 1.5, 0))
			for y in [0.7, 2.2]:
				LP.part(n, LP.box(Vector3(2.5, 0.14, 0.2)), LP.mat(ROPE), Vector3(0, y, 0),
						Vector3.ZERO, Vector3.ONE, false)
		"hut_flap":
			LP.part(n, LP.cyl(0.12, 1.8, 3.0, 7), LP.mat(HIDE), Vector3(0, 1.5, -1.6))
			LP.part(n, LP.box(Vector3(1.4, 2.2, 0.1)), LP.mat(HIDE.darkened(0.45)), Vector3(0, 0.95, 0.05),
					Vector3(-28, 0, 0))
		"portal":
			LP.part(n, LP.torus(1.0, 1.15, 14, 3), LP.mat(Color(0.95, 0.75, 0.35), 2.0, true),
					Vector3(0, 0.05, 0), Vector3.ZERO, Vector3.ONE, false)
			LP.part(n, LP.cyl(1.0, 1.0, 0.02, 14), LP.mat(Color(0.25, 0.2, 0.1)), Vector3(0, 0.02, 0),
					Vector3.ZERO, Vector3.ONE, false)
		_:
			n.add_child(placeholder())
	return n


static func placeholder() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = LP.box(Vector3.ONE)
	mi.material_override = LP.mat(Color(0.9, 0.1, 0.8))
	mi.position = Vector3(0, 0.5, 0)
	return mi


static func _sludge_mat() -> StandardMaterial3D:
	if _sludge == null:
		_sludge = StandardMaterial3D.new()
		_sludge.albedo_color = Color(0.09, 0.075, 0.06)
		_sludge.roughness = 0.12
		_sludge.metallic_specular = 0.8
	return _sludge
