extends "res://scripts/areas/area_base.gd"
## The Bleached Waste: churned mud flats under a dead, dirty sky.
## Contains the player's hut, Bolg, an old human ruin and a buried relic.

const HALF := 16.0
const SAND := Color(0.36, 0.31, 0.24)
const SAND_DARK := Color(0.2, 0.17, 0.13)
const BONE := Color(0.6, 0.56, 0.47)
const STONE := Color(0.3, 0.28, 0.25)
const HIDE := Color(0.3, 0.23, 0.17)
const MUD := Color(0.09, 0.075, 0.06)
const DEAD_WOOD := Color(0.17, 0.15, 0.13)
const BOLG_HOME := Vector3(3, 0, 1)
const BOLG_DUNE := Vector3(-12.5, 0, 12.5)
const BOLG_ROBE := Color(0.42, 0.38, 0.32)

var bolg = null
var belt = null


func build() -> void:
	area_name = "The Bleached Waste"
	bounds = Rect2(-HALF, -HALF, HALF * 2.0, HALF * 2.0)
	cam_size = 18.0
	spawns = {"start": Vector3(-2, 0, 11), "hut_door": Vector3(8, 0, -4.4)}

	# Overcast, sickly olive-grey sky; dirty haze; weak low sun.
	set_environment(Color(0.25, 0.24, 0.19), Color(0.42, 0.4, 0.34), 0.4,
			Color(0.27, 0.25, 0.2), 0.022)
	add_sun(Vector3(-32, 40, 0), Color(0.82, 0.78, 0.64), 0.75)
	add_ground(Vector2(140, 140))
	_edge_walls()
	_dunes()
	_puddles()
	_dead_trees()
	_rocks()
	_ruin()
	_ribcage()
	_hut()
	_relic()
	_dust()
	if not GameState.flags.get("bolg_dead", false):
		bolg = add_npc("bolg", "Bolg", BOLG_HOME, BOLG_ROBE,
				{"dialogue": "bolg", "bark": true, "bark_range": 7.0})


func sync_state() -> void:
	# World-state flags change what's in the world.
	if GameState.flags.get("bolg_dead", false):
		var spot := BOLG_HOME
		if is_instance_valid(bolg):
			spot = bolg.global_position
			npcs.erase(bolg)
			bolg.queue_free()
			bolg = null
		if belt == null and not GameState.flags.get("taken:bolg_belt", false):
			_spawn_belt(spot)
	elif GameState.flags.get("bolg_tricked", false) and is_instance_valid(bolg) and not bolg.buried:
		bolg.bury_at(BOLG_DUNE)


func _edge_walls() -> void:
	var t := 1.0
	blocker(Vector3(0, 2, -HALF - t / 2), Vector3(HALF * 2 + 2, 4, t))
	blocker(Vector3(0, 2, HALF + t / 2), Vector3(HALF * 2 + 2, 4, t))
	blocker(Vector3(-HALF - t / 2, 2, 0), Vector3(t, 4, HALF * 2 + 2))
	blocker(Vector3(HALF + t / 2, 2, 0), Vector3(t, 4, HALF * 2 + 2))


## Faceted dune field: flat inside the play square, rising beyond it.
func _dunes() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 7
	noise.frequency = 0.035
	var n := 44
	var extent := 120.0
	var cell := extent / n
	var half := extent / 2.0
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	for i in n:
		for j in n:
			var x0 := -half + i * cell
			var z0 := -half + j * cell
			var a := _dune_pt(noise, x0, z0)
			var b := _dune_pt(noise, x0 + cell, z0)
			var c := _dune_pt(noise, x0, z0 + cell)
			var d := _dune_pt(noise, x0 + cell, z0 + cell)
			_tri(verts, norms, cols, a, b, c)
			_tri(verts, norms, cols, b, d, c)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 1.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _dune_pt(noise: FastNoiseLite, x: float, z: float) -> Vector3:
	var edge := maxf(absf(x), absf(z))
	var t := smoothstep(HALF, HALF + 18.0, edge)
	var h := noise.get_noise_2d(x, z) * 0.5 + 0.5
	return Vector3(x, -0.04 + h * (0.06 + t * 8.0), z)


func _tri(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray,
		a: Vector3, b: Vector3, c: Vector3) -> void:
	var nrm := (b - a).cross(c - a).normalized()
	if nrm.y < 0.0:
		nrm = -nrm
	var h := (a.y + b.y + c.y) / 3.0
	var col := SAND_DARK.lerp(SAND, clampf(0.55 + h * 0.08 + nrm.x * 0.25, 0.0, 1.0))
	for v in [a, b, c]:
		verts.append(v)
		norms.append(nrm)
		cols.append(col)


## Standing pools of black sludge with a dull oily sheen. Walkable.
func _puddles() -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = MUD
	m.roughness = 0.12
	m.metallic_specular = 0.8
	var pools := [
		[Vector3(-3, 0, 4), 2.2, 1.3], [Vector3(6, 0, -1), 1.6, 1.0], [Vector3(-8, 0, 8), 2.8, 1.6],
		[Vector3(1, 0, -6), 1.4, 2.0], [Vector3(-12, 0, -2), 1.8, 1.1], [Vector3(10, 0, 9), 2.0, 1.2],
		[Vector3(13, 0, -6), 1.3, 0.9],
	]
	for i in pools.size():
		var p: Vector3 = pools[i][0]
		LP.part(self, LP.cyl(1.0, 1.0, 0.02, 7), m, p + Vector3(0, 0.01, 0),
				Vector3(0, i * 51.0, 0), Vector3(pools[i][1], 1, pools[i][2]), false)
		# Darker churned rim
		LP.part(self, LP.cyl(1.0, 1.0, 0.015, 7), LP.mat(SAND_DARK.darkened(0.3)),
				p + Vector3(0, 0.003, 0), Vector3(0, i * 51.0 + 20.0, 0),
				Vector3(pools[i][1] * 1.35, 1, pools[i][2] * 1.4), false)


## Leafless, crooked trunks. Nothing grows here any more.
func _dead_trees() -> void:
	var wood := LP.mat(DEAD_WOOD)
	var trees := [Vector3(-7, 0, -12), Vector3(12, 0, -2.5), Vector3(-14, 0, 9), Vector3(4, 0, 13)]
	for i in trees.size():
		var p: Vector3 = trees[i]
		var lean := 8.0 + i * 5.0
		LP.part(self, LP.cyl(0.08, 0.28, 4.2, 5), wood, p + Vector3(0, 2.0, 0),
				Vector3(lean, i * 70.0, 0))
		for k in 3:
			LP.part(self, LP.cyl(0.03, 0.09, 1.6 - k * 0.3, 4), wood,
					p + Vector3(0, 2.4 + k * 0.6, 0), Vector3(55 - k * 10, i * 70.0 + k * 115.0, 0),
					Vector3.ONE, false)
		blocker(p + Vector3(0, 1.5, 0), Vector3(0.6, 3, 0.6))


func _rocks() -> void:
	var rocks := [
		[Vector3(-4, 0, -10), 1.2], [Vector3(12, 0, 2), 1.5], [Vector3(-13, 0, 4), 1.8],
		[Vector3(-6, 0, 10), 1.0], [Vector3(13, 0, -14), 1.4], [Vector3(2, 0, -13), 0.9],
		[Vector3(-14, 0, -14), 1.6], [Vector3(11, 0, 13), 1.1],
	]
	var rock_mat := LP.mat(STONE)
	for i in rocks.size():
		var p: Vector3 = rocks[i][0]
		var r: float = rocks[i][1]
		LP.part(self, LP.ball(r, 6, 3), rock_mat, p + Vector3(0, r * 0.45, 0),
				Vector3(0, i * 47.0, 0), Vector3(1.2, 0.8, 1.0))
		blocker(p + Vector3(0, r * 0.5, 0), Vector3(r * 2.0, r, r * 1.8), deg_to_rad(i * 47.0))


## A broken road pillar from before. The Masters forbid reading old marks.
func _ruin() -> void:
	var it := add_interactable("ruin", "Old Stone Pillar", "examine", Vector3(-11, 0, -8),
			Vector3(3, 7, 3), {"desc": "A pillar of grey stone, too straight to be natural, with rusted iron ribs poking out. A green slab hangs off it, scratched with white marks: EX T 12.\n\nThe Masters forbid reading old marks. You can't read anyway."})
	var concrete := LP.mat(Color(0.38, 0.37, 0.34))
	var rust := LP.mat(Color(0.45, 0.22, 0.12))
	LP.part(it, LP.box(Vector3(1.3, 6.0, 1.3)), concrete, Vector3(0, 3.0, 0), Vector3(0, 0, 6))
	LP.part(it, LP.box(Vector3(5.0, 0.7, 2.6)), concrete, Vector3(1.2, 6.1, 0), Vector3(0, 10, -12))
	for k in 3:
		LP.part(it, LP.cyl(0.04, 0.04, 1.4, 4), rust, Vector3(-0.3 + k * 0.3, 6.6, 0.3),
				Vector3(10 * k - 10, 0, 15), Vector3.ONE, false)
	LP.part(it, LP.box(Vector3(2.2, 1.0, 0.12)), LP.mat(Color(0.12, 0.36, 0.2)),
			Vector3(0.3, 3.6, 0.72), Vector3(0, 0, -8))
	LP.part(it, LP.box(Vector3(1.6, 0.1, 0.13)), LP.mat(Color(0.85, 0.85, 0.8)),
			Vector3(0.3, 3.65, 0.73), Vector3(0, 0, -8), Vector3.ONE, false)
	# Rubble
	for k in 4:
		LP.part(it, LP.box(Vector3(0.8, 0.5, 0.7)), concrete,
				Vector3(-1.2 + k * 0.9, 0.25, 1.1 - k * 0.5), Vector3(0, k * 33.0, k * 7.0))


func _ribcage() -> void:
	var it := add_interactable("ribcage", "Huge Ribcage", "examine", Vector3(7, 0, 8),
			Vector3(6.5, 2.4, 3), {"desc": "The ribs of something that used to be bigger than you. The sand-worms picked it clean a long time ago."})
	var bone := LP.mat(BONE)
	LP.part(it, LP.box(Vector3(6.4, 0.35, 0.4)), bone, Vector3(0, 0.2, 0), Vector3(0, 0, 2))
	for i in 6:
		var x := -2.6 + i * 1.05
		var h := 2.5 - i * 0.22
		for s in [-1, 1]:
			LP.part(it, LP.cyl(0.07, 0.11, h, 5), bone, Vector3(x, h * 0.45, 0.6 * s),
					Vector3(-24 * s, 0, 0))
	LP.part(it, LP.ball(0.6, 6, 3), bone, Vector3(-3.4, 0.4, 0), Vector3(0, 0, 0),
			Vector3(1.4, 0.8, 1.0))


## The player's hut: a hide tent. Its flap leads inside.
func _hut() -> void:
	var c := Vector3(8, 0, -9)
	LP.part(self, LP.cyl(0.15, 3.0, 4.2, 7), LP.mat(HIDE), c + Vector3(0, 2.1, 0))
	var pole := LP.mat(Color(0.3, 0.22, 0.14))
	for k in 3:
		LP.part(self, LP.cyl(0.06, 0.06, 1.4, 4), pole, c + Vector3(0, 4.4, 0),
				Vector3(14, k * 120.0, 0), Vector3.ONE, false)
	blocker(c + Vector3(0, 2, 0), Vector3(5, 4, 5))
	var flap := add_interactable("hut_flap", "Your Hut", "door", Vector3(8, 0, -6.3),
			Vector3(1.8, 2.4, 1.2), {"area": "hut", "spawn": "door",
			"desc": "Your hut. Hides stitched over bone. It keeps the worst of the air out. Mostly."},
			false)
	LP.part(flap, LP.box(Vector3(1.5, 2.6, 0.1)), LP.mat(HIDE.darkened(0.45)),
			Vector3(0, 1.06, -0.4), Vector3(-35.5, 0, 0))


func _relic() -> void:
	if GameState.flags.get("taken:glass_eye", false):
		return
	var it := add_interactable("glass_eye", "Something Glinting", "pickup", Vector3(-9, 0, -4.5),
			Vector3(1.2, 0.8, 1.2), {"item": "glass_eye",
			"desc": "Something round and glassy pokes out of the sand, catching the sick light."},
			false)
	LP.part(it, LP.ball(0.5, 6, 3), LP.mat(SAND_DARK), Vector3(0, 0, 0),
			Vector3.ZERO, Vector3(1.4, 0.35, 1.2))
	LP.part(it, LP.cyl(0.24, 0.24, 0.14, 8), LP.mat(Color(0.08, 0.08, 0.09)),
			Vector3(0, 0.18, 0), Vector3(25, 0, 0))
	LP.part(it, LP.cyl(0.17, 0.17, 0.16, 8), LP.mat(Color(0.55, 0.85, 1.0), 1.8),
			Vector3(0, 0.19, 0), Vector3(25, 0, 0))


func _spawn_belt(spot: Vector3) -> void:
	var p := Vector3(spot.x, 0, spot.z)
	belt = add_interactable("bolg_belt", "Bolg's Rope Belt", "pickup", p,
			Vector3(1.4, 0.4, 1.4), {"item": "bolg_belt",
			"desc": "All that's left above the sand. Eleven knots."}, false)
	LP.part(belt, LP.cyl(0.9, 0.9, 0.02, 8), LP.mat(Color(0.35, 0.2, 0.12)),
			Vector3(0, 0.02, 0), Vector3.ZERO, Vector3.ONE, false)
	LP.part(belt, LP.torus(0.45, 0.55, 10, 4), LP.mat(Color(0.62, 0.52, 0.32)),
			Vector3(0, 0.06, 0), Vector3.ZERO, Vector3(1, 1, 0.7), false)


## Drifting sand in the poison air.
func _dust() -> void:
	var p := CPUParticles3D.new()
	p.amount = 160
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(22, 3, 22)
	p.direction = Vector3(1, 0, 0.3)
	p.spread = 15.0
	p.gravity = Vector3(0, -0.35, 0)
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 3.0
	var q := QuadMesh.new()
	q.size = Vector2(0.12, 0.12)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_color = Color(0.5, 0.48, 0.42, 0.45)
	q.material = m
	p.mesh = q
	p.position = Vector3(0, 2, 0)
	add_child(p)
