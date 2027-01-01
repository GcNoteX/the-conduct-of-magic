class_name MapPainter
extends RefCounted

## Draws the small things that stand on the town map: faces on pins, names, clocks and dashes

const ROUND := 40
const SHADOW := Color(0.05, 0.02, 0.05, 0.4)
const LABEL_FONT_SIZE := 21


## A face in a circle on a pin whose tip touches `tip`. Returns the middle of the circle.
static func pin(
	canvas: CanvasItem, tip: Vector2, radius: float, face: Texture2D, edge: Color
) -> Vector2:
	var centre := tip - Vector2(0, radius * 1.55)
	canvas.draw_set_transform(tip, 0.0, Vector2(1.0, 0.4))
	canvas.draw_circle(Vector2.ZERO, radius * 0.5, SHADOW)
	canvas.draw_set_transform(Vector2.ZERO)
	for layer: Array in [[4.0, CandlelitStyles.INK], [0.0, edge]]:
		var grow: float = layer[0]
		var colour: Color = layer[1]
		canvas.draw_circle(centre, radius + grow, colour, true, -1.0, true)
		canvas.draw_colored_polygon(
			[
				centre + Vector2(-radius * 0.55 - grow, radius * 0.75),
				centre + Vector2(radius * 0.55 + grow, radius * 0.75),
				tip + Vector2(0, grow * 0.8)
			],
			colour
		)
	var points: PackedVector2Array = []
	var uvs: PackedVector2Array = []
	for i in ROUND:
		var at := Vector2.from_angle(TAU * i / ROUND)
		points.append(centre + at * (radius - 4.0))
		uvs.append(Vector2(0.5, 0.5) + at * 0.5)
	canvas.draw_colored_polygon(points, Color.WHITE, uvs, face)
	canvas.draw_arc(centre, radius - 4.0, 0.0, TAU, ROUND, CandlelitStyles.INK, 2.0, true)
	return centre


## A small round badge with a mark such as "!"
static func badge(canvas: CanvasItem, at: Vector2, mark: String, colour: Color) -> void:
	canvas.draw_circle(at, 15.0, CandlelitStyles.INK, true, -1.0, true)
	canvas.draw_circle(at, 12.5, colour, true, -1.0, true)
	var font := CandlelitStyles.THEME.default_font
	var width := font.get_string_size(mark, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
	canvas.draw_string(
		font,
		at + Vector2(-width / 2.0, 7.5),
		mark,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		21,
		CandlelitStyles.INK
	)


## A badge with an hourglass, for somebody who can't wait
static func hourglass_badge(canvas: CanvasItem, at: Vector2, colour: Color) -> void:
	canvas.draw_circle(at, 17.0, CandlelitStyles.INK, true, -1.0, true)
	canvas.draw_circle(at, 14.5, colour, true, -1.0, true)
	for side: float in [-1.0, 1.0]:
		canvas.draw_colored_polygon(
			[at + Vector2(-6.0, 8.0 * side), at + Vector2(6.0, 8.0 * side), at], CandlelitStyles.INK
		)
		var bar := Vector2(0, 8.5 * side)
		canvas.draw_line(
			at + bar - Vector2(8, 0), at + bar + Vector2(8, 0), CandlelitStyles.INK, 3.0, true
		)


## A ring around a face that empties as time runs out
static func clock_ring(canvas: CanvasItem, centre: Vector2, radius: float, left: float) -> void:
	canvas.draw_arc(centre, radius + 6.0, 0.0, TAU, ROUND, CandlelitStyles.INK, 11.0, true)
	var start := -PI / 2.0
	canvas.draw_arc(
		centre,
		radius + 6.0,
		start,
		start + TAU * maxf(left, 0.01),
		ROUND,
		CandlelitStyles.WARNING,
		6.0,
		true
	)


## A name on a slip of parchment, centred on `at`. Returns the space it takes.
static func label(canvas: CanvasItem, at: Vector2, text: String, lit: bool) -> Rect2:
	var font := CandlelitStyles.THEME.default_font
	var size := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_FONT_SIZE)
	var box := Rect2(at - Vector2(size.x / 2.0 + 10.0, 16.0), Vector2(size.x + 20.0, 32.0))
	canvas.draw_rect(box.grow(2.0), CandlelitStyles.INK)
	canvas.draw_rect(box, CandlelitStyles.BRIGHT_GOLD if lit else CandlelitStyles.PARCHMENT)
	canvas.draw_string(
		font,
		Vector2(box.position.x + 10.0, at.y + 7.0),
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		LABEL_FONT_SIZE,
		CandlelitStyles.INK
	)
	return box.grow(2.0)


## A dashed line along several points
static func dashes(canvas: CanvasItem, points: PackedVector2Array, colour: Color) -> void:
	for layer: Array in [[9.0, CandlelitStyles.INK], [5.0, colour]]:
		var gap := 0.0
		for i in points.size() - 1:
			var length := points[i].distance_to(points[i + 1])
			var along := gap
			while along < length:
				var from := points[i].lerp(points[i + 1], along / length)
				var to := points[i].lerp(points[i + 1], minf(along + 13.0, length) / length)
				canvas.draw_line(from, to, layer[1], layer[0], true)
				along += 23.0
			gap = along - length


## The flag where a walk ends
static func flag(canvas: CanvasItem, at: Vector2, colour: Color) -> void:
	canvas.draw_circle(at, 9.0, CandlelitStyles.INK, true, -1.0, true)
	canvas.draw_circle(at, 6.0, colour, true, -1.0, true)
	canvas.draw_line(at, at - Vector2(0, 44), CandlelitStyles.INK, 4.0, true)
	var cloth: PackedVector2Array = [
		at - Vector2(0, 46), at + Vector2(28, -37), at - Vector2(0, 27)
	]
	canvas.draw_colored_polygon(cloth, colour)
	cloth.append(cloth[0])
	canvas.draw_polyline(cloth, CandlelitStyles.INK, 2.5, true)
