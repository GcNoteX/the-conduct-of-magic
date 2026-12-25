class_name OutlineBand
extends RefCounted
## The outline round the outside of a board's cells: chains every outer edge into closed loops,
## so StripArt can draw the band round each loop with mitred corners. BoardView uses it.


## Each loop of outer edges round `cells`, as corner points in unit hex space (hex size 1). Loops
## run clockwise round the item on screen, so the art's top edge (StripArt's left side) faces out.
static func loops(cells: Array[Vector2i]) -> Array[PackedVector2Array]:
	var inside: Dictionary[Vector2i, bool] = {}
	for c in cells:
		inside[c] = true
	# Each outer edge, keyed by the corner it starts from; corners run clockwise round each cell,
	# so each edge's end is the start of the next edge round the item
	var next: Dictionary[Vector2i, Vector2] = {}
	var start_point: Dictionary[Vector2i, Vector2] = {}
	for c in cells:
		var centre := Hex.to_pixel(c, 1.0)
		var corners := Hex.corners(centre, 1.0)
		for i in corners.size():
			var a := corners[i]
			var b := corners[(i + 1) % corners.size()]
			# The neighbour across this edge sits twice as far out as the edge's middle
			if not inside.has(Hex.from_pixel(a + b - centre, 1.0)):
				next[_key(a)] = b
				start_point[_key(a)] = a
	var out: Array[PackedVector2Array] = []
	while not next.is_empty():
		var first: Vector2i = next.keys()[0]
		var loop := PackedVector2Array([start_point[first]])
		var at := first
		while true:
			var b: Vector2 = next[at]
			next.erase(at)
			at = _key(b)
			if at == first or not next.has(at):
				break
			loop.append(b)
		out.append(loop)
	return out


## A corner as a whole-number key, so the corners neighbouring cells share match exactly
static func _key(p: Vector2) -> Vector2i:
	return Vector2i((p * 1000.0).round())
