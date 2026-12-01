extends RefCounted
## Helpers for the faceted low-poly look.
## Every primitive is converted to flat-shaded triangles, and meshes and
## materials are cached so repeated props/ogres share GPU resources.

static var _mats := {}
static var _meshes := {}
static var _highlight: StandardMaterial3D


static func mat(color: Color, emissive := 0.0, unshaded := false) -> StandardMaterial3D:
	var key := "%s|%s|%s" % [color.to_html(), emissive, unshaded]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 1.0
	if emissive > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emissive
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mats[key] = m
	return m


## Re-builds any mesh as flat-shaded triangles (one normal per face).
static func flat(source: Mesh) -> ArrayMesh:
	var arrays := source.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	if idx.is_empty():
		idx = PackedInt32Array(range(verts.size()))
	var out_v := PackedVector3Array()
	var out_n := PackedVector3Array()
	for i in range(0, idx.size() - 2, 3):
		var a := verts[idx[i]]
		var b := verts[idx[i + 1]]
		var c := verts[idx[i + 2]]
		var n := (b - a).cross(c - a)
		if n.length_squared() < 1e-10:
			continue  # degenerate (cone tips)
		n = n.normalized()
		var avg := norms[idx[i]] + norms[idx[i + 1]] + norms[idx[i + 2]]
		if n.dot(avg) < 0.0:
			n = -n
		out_v.append(a)
		out_v.append(b)
		out_v.append(c)
		out_n.append(n)
		out_n.append(n)
		out_n.append(n)
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = out_v
	out[Mesh.ARRAY_NORMAL] = out_n
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return mesh


static func cyl(top: float, bottom: float, height: float, sides := 8) -> ArrayMesh:
	var key := "cyl|%s|%s|%s|%s" % [top, bottom, height, sides]
	if not _meshes.has(key):
		var m := CylinderMesh.new()
		m.top_radius = top
		m.bottom_radius = bottom
		m.height = height
		m.radial_segments = sides
		m.rings = 0
		_meshes[key] = flat(m)
	return _meshes[key]


static func box(size: Vector3) -> ArrayMesh:
	var key := "box|%s" % size
	if not _meshes.has(key):
		var m := BoxMesh.new()
		m.size = size
		_meshes[key] = flat(m)
	return _meshes[key]


static func ball(radius: float, sides := 7, rings := 4) -> ArrayMesh:
	var key := "ball|%s|%s|%s" % [radius, sides, rings]
	if not _meshes.has(key):
		var m := SphereMesh.new()
		m.radius = radius
		m.height = radius * 2.0
		m.radial_segments = sides
		m.rings = rings
		_meshes[key] = flat(m)
	return _meshes[key]


static func torus(inner: float, outer: float, sides := 10, ring_sides := 4) -> ArrayMesh:
	var key := "torus|%s|%s|%s|%s" % [inner, outer, sides, ring_sides]
	if not _meshes.has(key):
		var m := TorusMesh.new()
		m.inner_radius = inner
		m.outer_radius = outer
		m.rings = sides
		m.ring_segments = ring_sides
		_meshes[key] = flat(m)
	return _meshes[key]


## Adds a mesh part under `parent`. Rotation in degrees.
static func part(parent: Node3D, mesh: Mesh, material: Material, pos: Vector3,
		rot := Vector3.ZERO, scl := Vector3.ONE, shadows := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.rotation_degrees = rot
	mi.scale = scl
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Combined bounds of every mesh under `node`, in `node`'s local space.
static func bounds(node: Node3D) -> AABB:
	var out := AABB()
	var first := true
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var rel: Transform3D = mi.transform
		var p = mi.get_parent()
		while p != null and p != node:
			rel = p.transform * rel
			p = p.get_parent()
		var box: AABB = rel * mi.get_aabb()
		out = box if first else out.merge(box)
		first = false
	return out


## Hover glow: an additive overlay on every mesh under `node`.
static func highlight(node: Node, on: bool) -> void:
	if _highlight == null:
		_highlight = StandardMaterial3D.new()
		_highlight.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_highlight.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_highlight.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_highlight.albedo_color = Color(1.0, 0.75, 0.35, 0.25)
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		mi.material_overlay = _highlight if on else null
