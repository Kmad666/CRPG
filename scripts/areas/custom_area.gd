extends "res://scripts/areas/area_base.gd"
## An area built from Level Editor data (see library.gd).
##
## Level data:
##   {"id", "name", "width", "depth", "ground", "env", "zoom", "next_uid",
##    "objects": [ ... ]}
## Object types:
##   prop  - {"model": prefab id or "custom:<model id>", "name", "desc",
##            "action": none|examine|pickup|door|talk, "solid",
##            "item_name", "target", "target_spawn", "dialogue", "say"}
##   npc   - {"name", "model": "ogre" or "custom:<id>", "robe", "eyes",
##            "dialogue", "say", "bark", "wander"}
##   spawn - {"spawn_id"}  (where doors can drop the player)
## Every object also has "uid", "pos" [x,y,z], "rot" (degrees), "scale",
## and optional "conditions": "flag, !other_flag, has:item, quest_done:id"
## — the object only exists while all of them are true (re-checked after
## every conversation), which is how the world reacts to your choices.
## Pickups may set "item_id" to give a story item from data/content.gd.

const Prefabs := preload("res://scripts/prefabs.gd")
const Models := preload("res://scripts/models.gd")
const OgreModel := preload("res://scripts/ogre_model.gd")
const Content := preload("res://scripts/data/content.gd")

const GROUNDS := {
	"mud": [Color(0.36, 0.31, 0.24), Color(0.2, 0.17, 0.13)],
	"sand": [Color(0.62, 0.52, 0.36), Color(0.45, 0.36, 0.24)],
	"ash": [Color(0.34, 0.33, 0.31), Color(0.19, 0.19, 0.19)],
	"stone": [Color(0.38, 0.37, 0.34), Color(0.26, 0.25, 0.23)],
	"planks": [Color(0.34, 0.25, 0.17), Color(0.24, 0.17, 0.11)],
}
const ENVS := [["waste", "Waste (overcast)"], ["night", "Night"], ["interior", "Interior"]]

var level: Dictionary = {}
var level_id := ""
var edit_mode := false
## Index-aligned with level.objects (null for things not built).
var object_nodes: Array = []


func build() -> void:
	var w := float(level.get("width", 32))
	var d := float(level.get("depth", 32))
	var env: String = level.get("env", "waste")
	area_name = str(level.get("name", "Untitled"))
	bounds = Rect2(-w / 2.0, -d / 2.0, w, d)
	cam_size = float(level.get("zoom", 18))
	_environment(env)
	add_ground(Vector2(w + 120, d + 120))
	_terrain(w, d, str(level.get("ground", "mud")), env)
	if edit_mode:
		_outline(w, d)
	else:
		_edge_walls(w, d)
		if env != "interior":
			_dust(w, d)
	object_nodes = []
	var objs: Array = level.get("objects", [])
	for i in objs.size():
		object_nodes.append(_build_object(objs[i], i))
	for o in objs:
		if o.get("type", "") == "spawn":
			spawns[str(o.get("spawn_id", "start"))] = _v3(o.get("pos", [0, 0, 0]))
	if spawns.is_empty():
		spawns["start"] = Vector3.ZERO


func _key(uid) -> String:
	return "%s:%s" % [level_id, str(uid)]


static func _v3(a) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


# --- Look ---------------------------------------------------------------------

func _environment(env: String) -> void:
	match env:
		"night":
			set_environment(Color(0.04, 0.05, 0.08), Color(0.25, 0.3, 0.42), 0.35,
					Color(0.06, 0.07, 0.1), 0.02)
			add_sun(Vector3(-40, -30, 0), Color(0.6, 0.7, 0.95), 0.35)
		"interior":
			set_environment(Color(0.03, 0.025, 0.02), Color(0.4, 0.32, 0.25), 0.45)
			add_sun(Vector3(-60, 30, 0), Color(1.0, 0.85, 0.6), 0.3)
		_:
			set_environment(Color(0.25, 0.24, 0.19), Color(0.42, 0.4, 0.34), 0.4,
					Color(0.27, 0.25, 0.2), 0.022)
			add_sun(Vector3(-32, 40, 0), Color(0.82, 0.78, 0.64), 0.75)


func _terrain(w: float, d: float, ground: String, env: String) -> void:
	var cols: Array = GROUNDS.get(ground, GROUNDS.mud)
	var light: Color = cols[0]
	var dark: Color = cols[1]
	if env == "interior":
		LP.part(self, LP.box(Vector3(w, 0.2, d)), LP.mat(light.lerp(dark, 0.4)), Vector3(0, -0.1, 0))
		return
	var noise := FastNoiseLite.new()
	noise.seed = 11
	noise.frequency = 0.035
	var ext := maxf(w, d) + 70.0
	var n := 44
	var cell := ext / n
	var half := ext / 2.0
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var colors := PackedColorArray()
	for i in n:
		for j in n:
			var x0 := -half + i * cell
			var z0 := -half + j * cell
			var a := _pt(noise, x0, z0, w, d)
			var b := _pt(noise, x0 + cell, z0, w, d)
			var c := _pt(noise, x0, z0 + cell, w, d)
			var e := _pt(noise, x0 + cell, z0 + cell, w, d)
			_tri(verts, norms, colors, a, b, c, light, dark)
			_tri(verts, norms, colors, b, e, c, light, dark)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = colors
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


func _pt(noise: FastNoiseLite, x: float, z: float, w: float, d: float) -> Vector3:
	var outside := maxf(absf(x) - w / 2.0, absf(z) - d / 2.0)
	var t := smoothstep(0.0, 18.0, outside)
	var h := noise.get_noise_2d(x, z) * 0.5 + 0.5
	return Vector3(x, -0.04 + h * (0.06 + t * 8.0), z)


func _tri(verts: PackedVector3Array, norms: PackedVector3Array, colors: PackedColorArray,
		a: Vector3, b: Vector3, c: Vector3, light: Color, dark: Color) -> void:
	var nrm := (b - a).cross(c - a).normalized()
	if nrm.y < 0.0:
		nrm = -nrm
	var h := (a.y + b.y + c.y) / 3.0
	var col := dark.lerp(light, clampf(0.55 + h * 0.08 + nrm.x * 0.25, 0.0, 1.0))
	for v in [a, b, c]:
		verts.append(v)
		norms.append(nrm)
		colors.append(col)


func _edge_walls(w: float, d: float) -> void:
	blocker(Vector3(0, 2, -d / 2.0 - 0.5), Vector3(w + 2, 4, 1))
	blocker(Vector3(0, 2, d / 2.0 + 0.5), Vector3(w + 2, 4, 1))
	blocker(Vector3(-w / 2.0 - 0.5, 2, 0), Vector3(1, 4, d + 2))
	blocker(Vector3(w / 2.0 + 0.5, 2, 0), Vector3(1, 4, d + 2))


## Drifting ash in the poison air.
func _dust(w: float, d: float) -> void:
	var p := CPUParticles3D.new()
	p.amount = 160
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(w * 0.7, 3, d * 0.7)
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


## Editor only: shows the walkable edge of the level.
func _outline(w: float, d: float) -> void:
	var m := LP.mat(Color(0.95, 0.75, 0.35, 1.0), 0.0, true)
	var t := 0.08
	LP.part(self, LP.box(Vector3(w, 0.04, t)), m, Vector3(0, 0.03, -d / 2.0), Vector3.ZERO, Vector3.ONE, false)
	LP.part(self, LP.box(Vector3(w, 0.04, t)), m, Vector3(0, 0.03, d / 2.0), Vector3.ZERO, Vector3.ONE, false)
	LP.part(self, LP.box(Vector3(t, 0.04, d)), m, Vector3(-w / 2.0, 0.03, 0), Vector3.ZERO, Vector3.ONE, false)
	LP.part(self, LP.box(Vector3(t, 0.04, d)), m, Vector3(w / 2.0, 0.03, 0), Vector3.ZERO, Vector3.ONE, false)


# --- Objects --------------------------------------------------------------------

func make_visual(model_id: String, robe := Color(0.42, 0.36, 0.28), eyes := Color(1.0, 0.55, 0.2)) -> Node3D:
	if model_id == "ogre":
		return OgreModel.build(robe, eyes)
	if model_id.begins_with("custom:"):
		var m = Library.models.get(model_id.substr(7))
		if m != null:
			return Models.build(m)
		var holder := Node3D.new()
		holder.add_child(Prefabs.placeholder())
		return holder
	return Prefabs.build(model_id)


func conditions_of(o: Dictionary) -> Array:
	var c = o.get("conditions", "")
	if c is Array:
		return c
	var out := []
	for part in str(c).split(","):
		var t := part.strip_edges()
		if t != "":
			out.append(t)
	return out


func _wanted(o: Dictionary) -> bool:
	return edit_mode or GameState.check(conditions_of(o))


## Adds/removes conditional objects to match the current world state.
func sync_state() -> void:
	if edit_mode:
		return
	var objs: Array = level.get("objects", [])
	for i in objs.size():
		var o: Dictionary = objs[i]
		if conditions_of(o).is_empty():
			continue
		var node = object_nodes[i]
		var have: bool = node != null and is_instance_valid(node) and not node.is_queued_for_deletion()
		var want := _wanted(o)
		if want and not have:
			object_nodes[i] = _build_object(o, i)
		elif have and not want:
			_remove_object_node(node)
			object_nodes[i] = null


func _remove_object_node(node: Node3D) -> void:
	if node.has_meta("block"):
		obstacles.erase(node.get_meta("block"))
	npcs.erase(node)
	node.queue_free()


func _build_object(o: Dictionary, i: int) -> Node3D:
	if not _wanted(o):
		return null
	var pos := _v3(o.get("pos", [0, 0, 0]))
	var rot_y := deg_to_rad(float(o.get("rot", 0)))
	var scl := maxf(float(o.get("scale", 1.0)), 0.05)
	var node: Node3D = null
	match str(o.get("type", "prop")):
		"spawn":
			node = _build_spawn(o, pos)
		"npc":
			node = _build_npc(o, pos, rot_y, scl)
		_:
			node = _build_prop(o, pos, rot_y, scl)
	if node != null:
		node.set_meta("obj", i)
	return node


func _scaled_bounds(vis: Node3D, scl: float) -> AABB:
	var bb := LP.bounds(vis)
	if bb.size.length() < 0.01:
		bb = AABB(Vector3(-0.5, 0, -0.5), Vector3.ONE)
	return AABB(bb.position * scl, bb.size * scl)


func _build_prop(o: Dictionary, pos: Vector3, rot_y: float, scl: float) -> Node3D:
	var uid = o.get("uid", 0)
	var action: String = o.get("action", "none")
	var solid: bool = o.get("solid", true)
	if not edit_mode and action == "pickup" and GameState.flags.get("taken:" + _key(uid), false):
		return null
	var vis := make_visual(str(o.get("model", "crate")))
	vis.scale = Vector3.ONE * scl
	var bb := _scaled_bounds(vis, scl)
	var holder: Node3D
	if action != "none" or edit_mode:
		var kind := "examine"
		var data := {"desc": str(o.get("desc", ""))}
		match action:
			"pickup":
				kind = "pickup"
				var story_item: String = o.get("item_id", "")
				if story_item != "" and Content.ITEMS.has(story_item):
					data["item"] = story_item
				else:
					var item_id := "lvl:" + _key(uid)
					var item_name: String = o.get("item_name", "")
					if item_name == "":
						item_name = str(o.get("name", "Thing"))
					data["item"] = item_id
					if not edit_mode:
						GameState.register_item(item_id, item_name, str(o.get("desc", "")))
			"door":
				kind = "door"
				data["area"] = str(o.get("target", "desert"))
				data["spawn"] = str(o.get("target_spawn", "start"))
			"talk":
				kind = "use"
				data["dialogue"] = dialogue_for(o)
		var it = InteractableScript.new()
		it.setup(_key(uid), str(o.get("name", "Thing")), kind, bb.size, data, solid)
		it.setup_box(bb)
		holder = it
	elif solid:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = bb.size
		cs.shape = box
		cs.position = bb.get_center()
		body.add_child(cs)
		holder = body
	else:
		holder = Node3D.new()
	holder.position = pos
	holder.rotation.y = rot_y
	holder.add_child(vis)
	add_child(holder)
	if solid and not edit_mode:
		var c := bb.get_center()
		var off := Vector2(c.x, c.z).rotated(-rot_y)
		holder.set_meta("block", block(Vector2(pos.x, pos.z) + off, Vector2(bb.size.x, bb.size.z), rot_y))
	return holder


func _build_npc(o: Dictionary, pos: Vector3, rot_y: float, scl: float) -> Node3D:
	var uid = o.get("uid", 0)
	var robe := Color(str(o.get("robe", "#6b5a48")))
	var eyes := Color(str(o.get("eyes", "#ff8c33")))
	var model_id: String = o.get("model", "ogre")
	var npc_name: String = o.get("name", "Ogre")
	if edit_mode:
		var vis := make_visual(model_id, robe, eyes)
		vis.scale = Vector3.ONE * scl
		var it = InteractableScript.new()
		it.setup(_key(uid), npc_name, "examine", Vector3.ONE, {}, true)
		it.setup_box(_scaled_bounds(vis, scl))
		it.position = pos
		it.rotation.y = rot_y
		it.add_child(vis)
		add_child(it)
		return it
	var custom: Node3D = null
	if model_id != "ogre":
		custom = make_visual(model_id)
	var data := {
		"dialogue": dialogue_for(o),
		"bark": bool(o.get("bark", false)),
		"bark_range": 6.5,
	}
	var n = add_npc(_key(uid), npc_name, Vector3(pos.x, 0, pos.z), robe, data, eyes, custom)
	n.rotation.y = rot_y
	n.model.scale = Vector3.ONE * scl
	n.model.position.y = pos.y  # negative = sunk into the ground
	n.buried = pos.y < -0.5
	n.wander_radius = float(o.get("wander", 0.0))
	return n


func _build_spawn(o: Dictionary, pos: Vector3) -> Node3D:
	if not edit_mode:
		return null
	var it = InteractableScript.new()
	it.setup("spawn", "Spawn: " + str(o.get("spawn_id", "start")), "examine",
			Vector3(1.2, 2.4, 1.2), {}, false)
	it.position = pos
	var gold := LP.mat(Color(0.95, 0.75, 0.35), 1.5, true)
	LP.part(it, LP.cyl(0.04, 0.04, 2.2, 4), LP.mat(Color(0.2, 0.17, 0.13)), Vector3(0, 1.1, 0))
	LP.part(it, LP.box(Vector3(0.7, 0.45, 0.04)), gold, Vector3(0.37, 1.95, 0), Vector3.ZERO, Vector3.ONE, false)
	LP.part(it, LP.torus(0.5, 0.6, 12, 3), gold, Vector3(0, 0.04, 0), Vector3.ZERO, Vector3.ONE, false)
	add_child(it)
	return it


## A dialogue for an NPC or talking object: a tree id from
## the Library (Dialogue Editor), or a simple one built from its "say" text.
static func dialogue_for(o: Dictionary):
	var tree_id: String = o.get("dialogue", "")
	if tree_id != "" and Library.dialogues.has(tree_id):
		return tree_id
	var say: String = o.get("say", "")
	if say.strip_edges() == "":
		say = "%s grunts and looks straight through you." % str(o.get("name", "The ogre"))
	return {
		"entry": [{"if": [], "node": "say"}],
		"nodes": {
			"say": {
				"speaker": str(o.get("name", "")),
				"text": say,
				"options": [{"text": "[Leave]", "next": "end"}],
			},
		},
	}
