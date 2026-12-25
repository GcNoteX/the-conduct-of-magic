class_name OutlineBand
extends RefCounted
## Draws the band around the outside of a board's cells: a strip of art along every outer edge,
## mitred where edges meet so the joins have no gaps, notches or overlaps. BoardView uses it.


## Every outer edge of `cells` as [from, to] in unit hex space (hex size 1), running clockwise
## round its cell on screen, so each edge's end is the next edge's start
static func outer_edges(cells: Array[Vector2i]) -> Array[PackedVector2Array]:
	var inside: Dictionary[Vector2i, bool] = {}
	for c in cells:
		inside[c] = true
	var edges: Array[PackedVector2Array] = []
	for c in cells:
		var centre := Hex.to_pixel(c, 1.0)
		var corners := Hex.corners(centre, 1.0)
		for i in corners.size():
			var a := corners[i]
			var b := corners[(i + 1) % corners.size()]
			# The neighbour across this edge sits twice as far out as the edge's middle
			if not inside.has(Hex.from_pixel(a + b - centre, 1.0)):
				edges.append(PackedVector2Array([a, b]))
	return edges


## Draws `tex` along `edges` on `canvas`, `width` pixels wide, with the art's top edge facing
## out. `to_screen` turns a unit-space point into the canvas's pixels. The art repeats along each
## edge, so the canvas needs texture repeat on.
static func draw(
	canvas: CanvasItem,
	edges: Array[PackedVector2Array],
	to_screen: Callable,
	tex: Texture2D,
	width: float,
	tint: Color,
) -> void:
	var starting_at: Dictionary[Vector2i, int] = {}
	var ending_at: Dictionary[Vector2i, int] = {}
	for i in edges.size():
		starting_at[_key(edges[i][0])] = i
		ending_at[_key(edges[i][1])] = i
	var tile_length := tex.get_width() * width / tex.get_height()
	for edge in edges:
		var a: Vector2 = to_screen.call(edge[0])
		var b: Vector2 = to_screen.call(edge[1])
		var before := edges[ending_at[_key(edge[0])]]
		var after := edges[starting_at[_key(edge[1])]]
		var out := _out(a, b)
		var mitre_a := _mitre(_out(before[0], before[1]), out) * width / 2.0
		var mitre_b := _mitre(out, _out(after[0], after[1])) * width / 2.0
		var u := a.distance_to(b) / tile_length
		canvas.draw_polygon(
			PackedVector2Array([a + mitre_a, b + mitre_b, b - mitre_b, a - mitre_a]),
			PackedColorArray([tint]),
			PackedVector2Array([Vector2(0, 0), Vector2(u, 0), Vector2(u, 1), Vector2(0, 1)]),
			tex
		)


## A corner as a whole-number key, so the corners neighbouring edges share match exactly
static func _key(p: Vector2) -> Vector2i:
	return Vector2i((p * 1000.0).round())


## The unit normal pointing out of the item from the outer edge a→b. Corners run clockwise on
## screen, so out is to the left of the way the edge runs.
static func _out(a: Vector2, b: Vector2) -> Vector2:
	return (b - a).orthogonal().normalized()


## The offset from a corner that lies one unit out from both edges meeting there
static func _mitre(out_1: Vector2, out_2: Vector2) -> Vector2:
	return (out_1 + out_2) / (1.0 + out_1.dot(out_2))
