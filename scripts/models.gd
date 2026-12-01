extends RefCounted
## Part-based models made in the Model Editor.
##
## A model is {"id", "name", "parts": [part, ...]}. Each part is a unit-sized
## primitive, placed with pos / rot (degrees) / size (scale), e.g.
##   {"shape": "cylinder", "pos": [0, 0.5, 0], "rot": [0, 0, 0],
##    "size": [1, 1, 1], "color": "#8a7a62", "glow": false,
##    "sides": 8, "taper": 1.0}
## Everything is flat-shaded low poly, like the rest of the game.

const LP := preload("res://scripts/lowpoly.gd")

const SHAPES := [
	["box", "Box"], ["cylinder", "Cylinder"], ["cone", "Cone"],
	["sphere", "Sphere"], ["torus", "Ring"],
]


static func new_part(shape: String) -> Dictionary:
	var p := {
		"shape": shape, "pos": [0.0, 0.5, 0.0], "rot": [0.0, 0.0, 0.0],
		"size": [1.0, 1.0, 1.0], "color": "#8a7a62", "glow": false,
		"sides": 8, "taper": 1.0,
	}
	match shape:
		"cone":
			p.taper = 0.0
		"sphere":
			p.sides = 7
		"torus":
			p.sides = 10
			p.taper = 0.3
			p.pos = [0.0, 0.1, 0.0]
	return p


static func part_mesh(p: Dictionary) -> Mesh:
	var sides := clampi(int(p.get("sides", 8)), 3, 32)
	var taper := float(p.get("taper", 1.0))
	match str(p.get("shape", "box")):
		"cylinder", "cone":
			return LP.cyl(snappedf(0.5 * clampf(taper, 0.0, 3.0), 0.001), 0.5, 1.0, sides)
		"sphere":
			return LP.ball(0.5, sides, maxi(2, sides / 2))
		"torus":
			var t := clampf(taper, 0.05, 0.95)
			return LP.torus(snappedf(0.5 * (1.0 - t), 0.001), 0.5, sides, 4)
	return LP.box(Vector3.ONE)


static func part_material(p: Dictionary) -> Material:
	var glow: bool = p.get("glow", false)
	return LP.mat(Color(str(p.get("color", "#8a7a62"))), 2.0 if glow else 0.0, glow)


static func build(model: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "Model"
	for p in model.get("parts", []):
		build_part(root, p)
	return root


static func build_part(parent: Node3D, p: Dictionary) -> MeshInstance3D:
	var size := v3(p.get("size", [1, 1, 1]))
	size = Vector3(maxf(absf(size.x), 0.01), maxf(absf(size.y), 0.01), maxf(absf(size.z), 0.01))
	return LP.part(parent, part_mesh(p), part_material(p), v3(p.get("pos", [0, 0, 0])),
			v3(p.get("rot", [0, 0, 0])), size)


static func tri_count(model: Dictionary) -> int:
	var n := 0
	for p in model.get("parts", []):
		n += part_mesh(p).surface_get_array_len(0) / 3
	return n


static func v3(a) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))
