@tool
class_name EnchantmentPainter
extends RefCounted

## Draws nodes, threads and finished enchantments onto any CanvasItem. Shapes come in thread
## units; `place` says where a point lands and `unit` how many pixels one thread is.

## How far endings turn aside, in degrees, when another thread is in the way
const ENDING_TURNS: Array[int] = [0, 60, -60, 120, -120]
## The room left for the node in the middle of the ending's art
const ENDING_START := 0.13
const PLAIN := &"plain"
## How strongly a waiting element node is filled with its colour
const ELEMENT_TINT := 0.22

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


## Short dashes along a thread, for showing where one could go
func dashed_thread(t: Vector4i, width: float, colour: Color) -> void:
	var ends := Binding.thread_ends(t)
	var a := Binding.to_point(ends[0])
	var b := Binding.to_point(ends[1])
	for i in 4:
		var from := a.lerp(b, 0.2 + i * 0.16)
		stroke(PackedVector2Array([place(from), place(from + (b - a) * 0.1)]), width, colour)


func dotted_thread(t: Vector4i, colour: Color) -> void:
	var ends := Binding.thread_ends(t)
	var a := Binding.to_point(ends[0])
	var b := Binding.to_point(ends[1])
	for i in range(2, 11):
		canvas.draw_circle(place(a.lerp(b, i / 12.0)), 0.013 * unit, colour, true, -1.0, true)


## A node waiting to be used. Its rune says what type it is, so it never depends on colour alone.
func node(cell: Vector2i, type: NodeType, alpha: float = 1.0, size: float = 1.0) -> void:
	var at := Transform2D(0.0, Vector2.ONE * size, 0.0, Binding.to_point(cell))
	_fill(type.backing, at, Color(CandlelitStyles.NIGHT, alpha))
	if type.id != PLAIN:
		_fill(type.tile, at, Color(type.colour, ELEMENT_TINT * alpha))
	_outline(type.tile, at, 0.02 * size, Color(type.colour, 0.85 * alpha))
	var ink := type.glow if type.id == PLAIN else type.colour.lerp(type.glow, 0.35)
	_art(type.rune, at, 0.026 * size, Color(ink, alpha))


func ring(cell: Vector2i, radius: float, width: float, colour: Color) -> void:
	var pixels := maxf(width * unit, 1.0)
	canvas.draw_arc(
		place(Binding.to_point(cell)), radius * unit, 0.0, TAU, 48, colour, pixels, true
	)


## Marks a node as wrong: a ring, and a small cross beside the rune so it doesn't hide it
func cross(cell: Vector2i, colour: Color) -> void:
	ring(cell, 0.28, 0.035, colour)
	var at := Binding.to_point(cell) + Vector2(0.24, -0.24)
	canvas.draw_circle(place(at), 0.1 * unit, CandlelitStyles.NIGHT, true, -1.0, true)
	for side: Vector2 in [Vector2(1, 1), Vector2(1, -1)]:
		stroke(
			PackedVector2Array([place(at - side * 0.05), place(at + side * 0.05)]), 0.035, colour
		)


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
## that endings should turn away from.
func enchantment(
	p: PlacedEnchantment, grown: float = 1.0, taken: Dictionary[Vector4i, bool] = {}
) -> void:
	var shape := p.shape
	var cells := p.cells()
	var late := maxf(0.001, (grown - 0.35) / 0.65)
	var lines: Array[Dictionary] = []
	for link in shape.links:
		var a := Binding.to_point(cells[link.x])
		var b := Binding.to_point(cells[link.y])
		var along := Transform2D(b - a, (b - a).orthogonal() * -1.0, a)
		lines.append({art = shape.link_art, at = along, squash = Vector2(1, grown), w = grown})
	if late > 0.001:
		for at in endings(p, cells, taken, late):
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
		frames.append(
			{art = shape.frame_art[shape.types[i]], at = at, squash = Vector2.ONE, w = grown}
		)
	# A soft glow first, then the coloured lines, then their bright middles
	var line_strokes := _strokes_of(lines)
	var frame_strokes := _strokes_of(frames)
	var all_strokes := line_strokes + frame_strokes
	_pass(all_strokes, 4.5, Color(shape.colour, 0.10 * grown))
	_pass(all_strokes, 2.6, Color(shape.colour, 0.16 * grown))
	_pass(line_strokes, 1.1, shape.colour)
	_pass(line_strokes, 0.5, shape.glow)
	for i in cells.size():
		var at := Transform2D(0.0, Vector2.ONE * minf(1.0, grown), 0.0, Binding.to_point(cells[i]))
		_fill(shape.types[i].backing, at, CandlelitStyles.NIGHT)
	_pass(frame_strokes, 1.1, shape.colour)
	_pass(frame_strokes, 0.5, shape.glow)
	for i in cells.size():
		var at := Transform2D(0.0, Binding.to_point(cells[i]))
		_art(shape.types[i].rune, at, 0.05, shape.types[i].colour)
		_art(shape.types[i].rune, at, 0.022, shape.types[i].glow)


## Every stroke of some art, ready to draw: its points in pixels and its width in threads
func _strokes_of(parts: Array[Dictionary]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for part in parts:
		var art: StrokeArt = part.art
		var to_pixels: Transform2D = _to_pixels() * part.at * Transform2D().scaled(part.squash)
		for i in art.strokes.size():
			out.append(
				{points = to_pixels * art.strokes[i], width = art.widths[i] * (0.4 + 0.6 * part.w)}
			)
	return out


func _pass(strokes: Array[Dictionary], thickness: float, colour: Color) -> void:
	for line in strokes:
		stroke(line.points, line.width * thickness, colour)


func _to_pixels() -> Transform2D:
	return Transform2D(0.0, Vector2.ONE * unit, 0.0, middle)


func _art(art: StrokeArt, at: Transform2D, width: float, colour: Color) -> void:
	for line in art.strokes:
		stroke(_to_pixels() * at * line, width, colour)


func _fill(outline: PackedVector2Array, at: Transform2D, colour: Color) -> void:
	if absf(at.determinant()) > 0.01:
		canvas.draw_colored_polygon(_to_pixels() * at * outline, colour)


func _outline(outline: PackedVector2Array, at: Transform2D, width: float, colour: Color) -> void:
	var points := _to_pixels() * at * outline
	points.append(points[0])
	canvas.draw_polyline(points, colour, maxf(width * unit, 1.0), true)


## Where each loose end's flourish goes. It points away from the thread, and turns aside when
## another thread already runs that way.
func endings(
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
