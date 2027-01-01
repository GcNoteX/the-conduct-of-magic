@tool
class_name EnchantmentPainter
extends RefCounted

## Draws nodes, threads and finished enchantments onto any CanvasItem. Shapes come in thread
## units; `place` says where a point lands and `unit` how many pixels one thread is.

## How far endings turn aside, in degrees, when another thread is in the way
const ENDING_TURNS: Array[int] = [0, 60, -60, 120, -120]
## The room left for the node in the middle of the ending's art
const ENDING_START := 0.13
## Stands in for the tile of a node that can be any type, until it lies on a real one
const ANY_TILE: PackedVector2Array = [
	Vector2(0.16, 0),
	Vector2(0.08, 0.139),
	Vector2(-0.08, 0.139),
	Vector2(-0.16, 0),
	Vector2(-0.08, -0.139),
	Vector2(0.08, -0.139),
]

var canvas: CanvasItem
var middle := Vector2.ZERO
var unit := 100.0


func _init(new_canvas: CanvasItem, new_middle: Vector2, new_unit: float) -> void:
	canvas = new_canvas
	middle = new_middle
	unit = new_unit


func place(point: Vector2) -> Vector2:
	return middle + point * unit


func stroke(points: PackedVector2Array, width: float, colour: Color) -> void:
	var pixels := maxf(width * unit, 1.0)
	canvas.draw_polyline(points, colour, pixels, true)
	if pixels > 2.0:
		for end: Vector2 in [points[0], points[-1]]:
			canvas.draw_circle(end, pixels / 2.0, colour, true, -1.0, true)


func thread(t: Vector4i, width: float, colour: Color) -> void:
	var ends := Binding.thread_ends(t)
	stroke(
		PackedVector2Array([place(Binding.to_point(ends[0])), place(Binding.to_point(ends[1]))]),
		width,
		colour
	)


func dotted_thread(t: Vector4i, colour: Color) -> void:
	var ends := Binding.thread_ends(t)
	var a := Binding.to_point(ends[0])
	var b := Binding.to_point(ends[1])
	for i in range(2, 11):
		canvas.draw_circle(place(a.lerp(b, i / 12.0)), 0.013 * unit, colour, true, -1.0, true)


func node(cell: Vector2i, type: NodeType, alpha: float = 1.0) -> void:
	var at := Transform2D(0.0, Binding.to_point(cell))
	_fill(type.backing, at, Color(CandlelitStyles.NIGHT, alpha))
	_outline(type.tile, at, 0.016, Color(type.colour, 0.6 * alpha))
	var ink := type.glow if type.id == &"plain" else type.colour
	_art(type.rune, at, 1.0, 0.022, Color(ink, alpha))


## A well: the triangle between three nodes, with flattened corners
func well(cells: PackedVector2Array, colour: Color) -> void:
	var corners: Array[Vector2] = []
	var centre := Vector2.ZERO
	for cell in cells:
		var p := Binding.to_point(Vector2i(cell))
		corners.append(p)
		centre += p / 3.0
	for i in 3:
		corners[i] = centre + (corners[i] - centre) * 0.8
	var outline: PackedVector2Array = []
	for i in 3:
		outline.append(place(corners[i].lerp(corners[(i + 2) % 3], 0.2)))
		outline.append(place(corners[i].lerp(corners[(i + 1) % 3], 0.2)))
	canvas.draw_colored_polygon(outline, colour)


## Draws a finished enchantment. `grown` runs from 0 to 1 as it wakes up. `taken` holds threads
## that endings should turn away from. `nodes` is the binding it lies on, which settles the cells
## that take any type.
func enchantment(
	p: PlacedEnchantment,
	grown: float = 1.0,
	taken: Dictionary[Vector4i, bool] = {},
	nodes: Dictionary[Vector2i, NodeType] = {}
) -> void:
	var shape := p.shape
	var cells := p.cells()
	var types: Array[NodeType] = []
	for i in cells.size():
		types.append(nodes.get(cells[i]) if shape.types[i] == null else shape.types[i])
	var late := maxf(0.001, (grown - 0.35) / 0.65)
	var lines: Array[Dictionary] = []
	for link in shape.links:
		var a := Binding.to_point(cells[link.x])
		var b := Binding.to_point(cells[link.y])
		var along := Transform2D(b - a, (b - a).orthogonal() * -1.0, a)
		lines.append({art = shape.link_art, at = along, squash = Vector2(1, grown), w = grown})
	if late > 0.001:
		for at in _endings(p, cells, taken, late):
			lines.append({art = shape.end_art, at = at, squash = Vector2.ONE, w = late})
		if shape.heart_art != null:
			var centre := Vector2.ZERO
			for cell in cells:
				centre += Binding.to_point(cell) / cells.size()
			var at := Transform2D(0.0, Vector2.ONE * late, 0.0, centre)
			lines.append({art = shape.heart_art, at = at, squash = Vector2.ONE, w = late})
	var frames: Array[Dictionary] = []
	for i in cells.size():
		var at := Transform2D(0.0, Vector2.ONE * grown, 0.0, Binding.to_point(cells[i]))
		frames.append({art = _frame(shape, types[i]), at = at, squash = Vector2.ONE, w = grown})
	# A soft glow first, then the coloured lines, then their bright middles
	_pass(lines + frames, 4.5, Color(shape.colour, 0.10 * grown))
	_pass(lines + frames, 2.6, Color(shape.colour, 0.16 * grown))
	_pass(lines, 1.1, shape.colour)
	_pass(lines, 0.5, shape.glow)
	for i in cells.size():
		var at := Transform2D(0.0, Vector2.ONE * minf(1.0, grown), 0.0, Binding.to_point(cells[i]))
		_fill(types[i].backing if types[i] else ANY_TILE, at, CandlelitStyles.NIGHT)
	_pass(frames, 1.1, shape.colour)
	_pass(frames, 0.5, shape.glow)
	for i in cells.size():
		var at := Transform2D(0.0, Binding.to_point(cells[i]))
		if types[i] == null:
			any_mark(cells[i], shape.glow)
			continue
		_art(types[i].rune, at, 1.0, 0.05, types[i].colour)
		_art(types[i].rune, at, 1.0, 0.022, types[i].glow)


## A node that can be any type, before it lies on a real one
func any_node(cell: Vector2i) -> void:
	var at := Transform2D(0.0, Binding.to_point(cell))
	_fill(ANY_TILE, at, CandlelitStyles.NIGHT)
	_outline(ANY_TILE, at, 0.016, Color(CandlelitStyles.CREAM, 0.6))
	any_mark(cell, CandlelitStyles.CREAM)


## The mark of a node that can be any type: a small open ring
func any_mark(cell: Vector2i, colour: Color) -> void:
	var at := place(Binding.to_point(cell))
	canvas.draw_arc(at, 0.055 * unit, 0.0, TAU, 24, colour, maxf(0.022 * unit, 1.0), true)


## The ornament around a node, or the nearest thing if it has none for that type
func _frame(shape: EnchantmentShape, type: NodeType) -> StrokeArt:
	if shape.frame_art.has(type):
		return shape.frame_art[type]
	for other in shape.frame_art:
		if other.id == &"plain":
			return shape.frame_art[other]
	return StrokeArt.new() if shape.frame_art.is_empty() else shape.frame_art.values()[0]


func _pass(parts: Array[Dictionary], thickness: float, colour: Color) -> void:
	for part in parts:
		var at: Transform2D = part.at
		var art: StrokeArt = part.art
		var squash: Vector2 = part.squash
		for i in art.strokes.size():
			var points: PackedVector2Array = []
			for point in art.strokes[i]:
				points.append(place(at * (point * squash)))
			stroke(points, art.widths[i] * thickness * (0.4 + 0.6 * part.w), colour)


func _art(art: StrokeArt, at: Transform2D, size: float, width: float, colour: Color) -> void:
	for line in art.strokes:
		var points: PackedVector2Array = []
		for point in line:
			points.append(place(at * (point * size)))
		stroke(points, width, colour)


func _fill(outline: PackedVector2Array, at: Transform2D, colour: Color) -> void:
	var points: PackedVector2Array = []
	for point in outline:
		points.append(place(at * point))
	if absf(at.determinant()) > 0.01:
		canvas.draw_colored_polygon(points, colour)


func _outline(outline: PackedVector2Array, at: Transform2D, width: float, colour: Color) -> void:
	var points: PackedVector2Array = []
	for point in outline:
		points.append(place(at * point))
	points.append(points[0])
	canvas.draw_polyline(points, colour, maxf(width * unit, 1.0), true)


## Where each loose end's flourish goes. It points away from the thread, and turns aside when
## another thread already runs that way.
func _endings(
	p: PlacedEnchantment, cells: Array[Vector2i], taken: Dictionary[Vector4i, bool], late: float
) -> Array[Transform2D]:
	var out: Array[Transform2D] = []
	for i in cells.size():
		var here := Binding.to_point(cells[i])
		var joined: Array[Vector2] = []
		for link in p.shape.links:
			if link.x == i:
				joined.append(Binding.to_point(cells[link.y]))
			elif link.y == i:
				joined.append(Binding.to_point(cells[link.x]))
		if joined.size() == 1:
			var away := (here - joined[0]).angle()
			for turn in ENDING_TURNS:
				var angle := away + deg_to_rad(turn)
				var next := _neighbour_towards(cells[i], angle)
				if not taken.has(Binding.thread(cells[i], next)):
					out.append(_ending(here, angle, late))
					break
		elif p.shape.ends_on_corners and joined.size() == 2:
			var away := (here * 2.0 - joined[0] - joined[1]).angle()
			out.append(_ending(here, away, 0.85 * late))
	return out


func _ending(here: Vector2, angle: float, size: float) -> Transform2D:
	var start := Vector2.from_angle(angle) * ENDING_START * (1.0 - size)
	return Transform2D(angle, Vector2.ONE * size, 0.0, here + start)


func _neighbour_towards(cell: Vector2i, angle: float) -> Vector2i:
	var want := Binding.to_point(cell) + Vector2.from_angle(angle)
	var best := cell
	for next in Hex.neighbours(cell):
		var closer := (
			Binding.to_point(next).distance_to(want) < Binding.to_point(best).distance_to(want)
		)
		if best == cell or closer:
			best = next
	return best
