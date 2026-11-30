class_name SpatialHash
extends RefCounted
## Uniform grid (64 px cells) over living animals, rebuilt once per physics tick.
## Perception, schooling and separation query cells instead of all pairs (spec 13).

var cell: float = 64.0
var cells: Dictionary = {}   # Vector2i -> Array[Animal]


func rebuild(animals: Array) -> void:
	cells.clear()
	for a in animals:
		if not a.alive:
			continue
		var k = Vector2i(int(floor(a.global_position.x / cell)), int(floor(a.global_position.y / cell)))
		var arr = cells.get(k)
		if arr == null:
			arr = []
			cells[k] = arr
		arr.append(a)


## Animals whose cell intersects the query circle (caller validates exact distance).
## Returned in stable entity-ID order so decisions never depend on insertion order.
func query(p: Vector2, r: float) -> Array:
	var out = []
	var x0 = int(floor((p.x - r) / cell))
	var x1 = int(floor((p.x + r) / cell))
	var y0 = int(floor((p.y - r) / cell))
	var y1 = int(floor((p.y + r) / cell))
	var filled = 0
	for cy in range(y0, y1 + 1):
		for cx in range(x0, x1 + 1):
			var arr = cells.get(Vector2i(cx, cy))
			if arr:
				out.append_array(arr)
				filled += 1
	# each cell list is already in ID order (built from the ID-ordered registry)
	if filled > 1:
		out.sort_custom(_by_id)
	return out


static func _by_id(a, b) -> bool:
	return a.entity_id < b.entity_id


func query_radius(p: Vector2, r: float) -> Array:
	var out = []
	for a in query(p, r):
		if a.global_position.distance_to(p) <= r:
			out.append(a)
	return out
