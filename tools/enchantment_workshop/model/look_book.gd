@tool
class_name LookBook
extends RefCounted

## The line styles to choose from: the ones enchantments have already, and some simple ones drawn
## here so a new enchantment doesn't have to look like an old one

const START := 0.145
const END := 0.855
const LINE := 0.05
const THIN := 0.03
const SNAP := 0.001
const POINTS := 24


## The simple styles, for these kinds of node
static func simple(types: Array[NodeType]) -> Array[EnchantmentLook]:
	return [
		_look("Plain line", types, [_straight(0.0, LINE)], [_dot(0.24, 0.035, 0.05)]),
		_look(
			"Two lines",
			types,
			[_straight(0.05, 0.04), _straight(-0.05, 0.04)],
			[_line([0.16, 0, 0.42, 0], 0.04), _line([0.34, 0.1, 0.34, -0.1], THIN)]
		),
		_look("Wave", types, [_wave(0.07, 2.0, LINE)], [_curl()]),
		_look(
			"Zigzag",
			types,
			[_zigzag(0.09, 6, 0.045)],
			[_line([0.16, 0, 0.3, 0.1, 0.34, -0.1, 0.5, 0], 0.04)]
		),
		_look("Beads", types, _beads(5), [_dot(0.24, 0.03, 0.045), _dot(0.36, 0.02, 0.035)]),
		_look(
			"Dashes",
			types,
			[
				_line([0.17, 0, 0.3, 0], LINE),
				_line([0.43, 0, 0.57, 0], LINE),
				_line([0.7, 0, 0.83, 0], LINE)
			],
			[_line([0.18, 0, 0.26, 0], LINE), _line([0.35, 0, 0.4, 0], 0.04)]
		),
		_look(
			"Thorns",
			types,
			[_straight(0.0, 0.045)] + _thorns(),
			[_line([0.16, 0, 0.48, 0], 0.045), _line([0.26, 0.11, 0.34, 0, 0.26, -0.11], THIN)]
		),
		_look(
			"Arrows",
			types,
			[_straight(0.0, 0.04)] + _arrows(),
			[_line([0.16, 0, 0.46, 0], 0.04), _line([0.34, 0.11, 0.48, 0, 0.34, -0.11], 0.04)]
		),
	]


static func _look(name: String, types: Array[NodeType], link: Array, end: Array) -> EnchantmentLook:
	var out := EnchantmentLook.new()
	out.display_name = name
	out.link_art = _art(link)
	out.end_art = _art(end)
	for type in types:
		var outline: PackedVector2Array = type.backing.duplicate()
		outline.append(outline[0])
		out.frame_art[type] = _art([{points = outline, width = 0.036}])
	return out


## Each stroke is {points, width}
static func _art(strokes: Array) -> StrokeArt:
	var out := StrokeArt.new()
	for stroke: Dictionary in strokes:
		var points: PackedVector2Array = []
		for point: Vector2 in stroke.points:
			# Each number by itself, so the file gets 0.265 and not 0.26500002
			points.append(Vector2(snappedf(point.x, SNAP), snappedf(point.y, SNAP)))
		out.strokes.append(points)
		out.widths.append(stroke.width)
	return out


static func _line(numbers: Array, width: float) -> Dictionary:
	var points: PackedVector2Array = []
	for i in range(0, numbers.size(), 2):
		points.append(Vector2(numbers[i], numbers[i + 1]))
	return {points = points, width = width}


static func _straight(side: float, width: float) -> Dictionary:
	return _line([START, side, END, side], width)


static func _wave(height: float, waves: float, width: float) -> Dictionary:
	var points: PackedVector2Array = []
	for i in POINTS + 1:
		var at := float(i) / POINTS
		points.append(Vector2(lerpf(START, END, at), sin(at * waves * TAU) * height))
	return {points = points, width = width}


static func _zigzag(height: float, corners: int, width: float) -> Dictionary:
	var points: PackedVector2Array = [Vector2(START, 0)]
	for i in corners:
		var at := (i + 0.5) / corners
		points.append(Vector2(lerpf(START, END, at), height if i % 2 == 0 else -height))
	points.append(Vector2(END, 0))
	return {points = points, width = width}


static func _dot(at: float, radius: float, width: float) -> Dictionary:
	var points: PackedVector2Array = []
	for i in 9:
		points.append(Vector2(at, 0) + Vector2.from_angle(i * TAU / 8.0) * radius)
	return {points = points, width = width}


static func _beads(count: int) -> Array:
	var out: Array = [_straight(0.0, 0.02)]
	for i in count:
		out.append(_dot(lerpf(START, END, (i + 0.5) / count), 0.022, 0.045))
	return out


static func _thorns() -> Array:
	var out: Array = []
	for i in 4:
		var at := lerpf(START, END, (i + 0.7) / 4.0)
		var side := 0.12 if i % 2 == 0 else -0.12
		out.append(_line([at, 0, at - 0.07, side], THIN))
	return out


static func _arrows() -> Array:
	var out: Array = []
	for i in 3:
		var at := lerpf(START, END, (i + 0.65) / 3.0)
		out.append(_line([at - 0.07, 0.09, at, 0, at - 0.07, -0.09], THIN))
	return out


static func _curl() -> Dictionary:
	var points: PackedVector2Array = [Vector2(0.16, 0)]
	for i in range(0, POINTS + 1):
		var at := float(i) / POINTS
		var middle := Vector2(0.37, 0.0)
		points.append(middle + Vector2.from_angle(PI - at * TAU * 1.25) * lerpf(0.13, 0.03, at))
	return {points = points, width = 0.04}
