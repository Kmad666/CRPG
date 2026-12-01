extends RefCounted
## Grid pathfinding (AStarGrid2D) over an area's walkable rectangle.
## Obstacles are footprint rectangles grown by the walker radius, so
## paths keep hulking ogres clear of furniture. Paths are string-pulled
## so movement goes in straight lines where it can.

const CELL := 0.5

var astar := AStarGrid2D.new()
var origin := Vector2.ZERO
var size := Vector2i.ZERO


func setup(bounds: Rect2, obstacles: Array, pad: float) -> void:
	origin = bounds.position
	size = Vector2i(ceili(bounds.size.x / CELL), ceili(bounds.size.y / CELL))
	astar = AStarGrid2D.new()
	astar.region = Rect2i(Vector2i.ZERO, size)
	astar.cell_size = Vector2.ONE
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	astar.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	astar.update()
	for r in obstacles:
		var rect: Rect2 = r
		_fill(rect.grow(pad))
	var inner := bounds.grow(-pad)
	for x in size.x:
		for y in size.y:
			var c := Vector2i(x, y)
			if not inner.has_point(cell_center(c)):
				astar.set_point_solid(c, true)


func _fill(r: Rect2) -> void:
	var a := cell_of(r.position)
	var b := cell_of(r.end)
	for x in range(maxi(a.x, 0), mini(b.x, size.x - 1) + 1):
		for y in range(maxi(a.y, 0), mini(b.y, size.y - 1) + 1):
			astar.set_point_solid(Vector2i(x, y), true)


func cell_of(p: Vector2) -> Vector2i:
	return Vector2i(floori((p.x - origin.x) / CELL), floori((p.y - origin.y) / CELL))


func cell_center(c: Vector2i) -> Vector2:
	return origin + (Vector2(c) + Vector2(0.5, 0.5)) * CELL


func walkable(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < size.x and c.y < size.y \
			and not astar.is_point_solid(c)


func nearest_free(c: Vector2i, max_r := 20) -> Vector2i:
	if walkable(c):
		return c
	for r in range(1, max_r):
		var best := Vector2i(-1, -1)
		var best_d := INF
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var n := c + Vector2i(dx, dy)
				if walkable(n):
					var d := float(dx * dx + dy * dy)
					if d < best_d:
						best_d = d
						best = n
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)


func find_path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var a := nearest_free(cell_of(Vector2(from.x, from.z)))
	var goal := cell_of(Vector2(to.x, to.z))
	var b := nearest_free(goal)
	if a.x < 0 or b.x < 0:
		return out
	var ids := astar.get_id_path(a, b)
	if ids.is_empty():
		return out
	var pts: Array[Vector3] = []
	for c in ids:
		var w := cell_center(c)
		pts.append(Vector3(w.x, 0, w.y))
	if b == goal:
		pts[pts.size() - 1] = Vector3(to.x, 0, to.z)
	# String-pull: skip waypoints we can see past.
	var cur := Vector3(from.x, 0, from.z)
	var i := 0
	while i < pts.size():
		var j := pts.size() - 1
		while j > i and not _clear(cur, pts[j]):
			j -= 1
		out.append(pts[j])
		cur = pts[j]
		i = j + 1
	return out


func _clear(a: Vector3, b: Vector3) -> bool:
	var start := cell_of(Vector2(a.x, a.z))
	var steps := ceili(a.distance_to(b) / (CELL * 0.4))
	if steps == 0:
		return true
	for s in steps + 1:
		var p := a.lerp(b, float(s) / steps)
		var c := cell_of(Vector2(p.x, p.z))
		if c != start and not walkable(c):
			return false
	return true
