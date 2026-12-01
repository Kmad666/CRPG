extends Node3D
## Base for every area (map). An area builds its own geometry, lights,
## interactables and NPCs, and tells the world:
##   bounds     - walkable rectangle (x, z) for the nav grid
##   obstacles  - footprint rects that block paths
##   exits      - rects that move the player to another area
##   spawns     - named arrival points

const LP := preload("res://scripts/lowpoly.gd")
const InteractableScript := preload("res://scripts/interactable.gd")
const NpcScript := preload("res://scripts/npc.gd")

var area_name := ""
var bounds := Rect2(-10, -10, 20, 20)
var spawns := {}
var obstacles: Array = []
var exits: Array = []
var npcs: Array = []
var cam_size := 18.0
var nav = null


## Override: build everything.
func build() -> void:
	pass


## Override: react to world-state flags (called after build and after dialogue).
func sync_state() -> void:
	pass


## Override for doors that open/close in place. Return true if paths changed.
func toggle_door(_door) -> bool:
	return false


func get_obstacles() -> Array:
	return obstacles


func set_environment(bg: Color, ambient: Color, ambient_energy: float,
		fog_color := Color.BLACK, fog_density := 0.0) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = bg
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = ambient
	env.ambient_light_energy = ambient_energy
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	if fog_density > 0.0:
		env.fog_enabled = true
		env.fog_light_color = fog_color
		env.fog_density = fog_density
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func add_sun(rot: Vector3, color: Color, energy: float, shadows := true) -> DirectionalLight3D:
	var s := DirectionalLight3D.new()
	s.rotation_degrees = rot
	s.light_color = color
	s.light_energy = energy
	s.shadow_enabled = shadows
	s.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	s.directional_shadow_max_distance = 45.0
	add_child(s)
	return s


func add_lamp(pos: Vector3, color: Color, energy: float, light_range: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = light_range
	l.shadow_enabled = false
	add_child(l)
	return l


## Invisible floor collider; top surface at y = 0.
func add_ground(size: Vector2, center := Vector2.ZERO) -> void:
	var body := StaticBody3D.new()
	body.position = Vector3(center.x, -0.5, center.y)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(size.x, 1.0, size.y)
	cs.shape = bs
	body.add_child(cs)
	add_child(body)


## Collider that also blocks pathfinding. `center` is the box center.
func blocker(center: Vector3, size: Vector3, rot_y := 0.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = center
	body.rotation.y = rot_y
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	body.add_child(cs)
	add_child(body)
	block(Vector2(center.x, center.z), Vector2(size.x, size.z), rot_y)
	return body


## Footprint only (blocks paths, no collider).
func block(center: Vector2, size: Vector2, rot_y := 0.0) -> Rect2:
	var hx := size.x / 2.0
	var hz := size.y / 2.0
	var c := absf(cos(rot_y))
	var s := absf(sin(rot_y))
	var ex := hx * c + hz * s
	var ez := hx * s + hz * c
	var r := Rect2(center.x - ex, center.y - ez, ex * 2.0, ez * 2.0)
	obstacles.append(r)
	return r


func add_interactable(id: String, display_name: String, kind: String, pos: Vector3,
		size: Vector3, data := {}, solid := true) -> StaticBody3D:
	var it = InteractableScript.new()
	it.setup(id, display_name, kind, size, data, solid)
	it.name = id
	it.position = pos
	add_child(it)
	if solid:
		block(Vector2(pos.x, pos.z), Vector2(size.x, size.z))
	return it


func add_npc(id: String, display_name: String, pos: Vector3, robe: Color,
		data := {}, eyes := Color(1.0, 0.55, 0.2), visual: Node3D = null) -> CharacterBody3D:
	var n = NpcScript.new()
	n.setup(id, display_name, robe, data)
	n.eyes = eyes
	n.custom_visual = visual
	n.name = id
	n.position = pos
	n.nav = nav
	add_child(n)
	npcs.append(n)
	return n


func add_exit(rect: Rect2, area_id: String, spawn_id: String) -> void:
	exits.append({"rect": rect, "area": area_id, "spawn": spawn_id})
