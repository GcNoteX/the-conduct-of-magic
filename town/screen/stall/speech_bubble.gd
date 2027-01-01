class_name SpeechBubble
extends MarginContainer

## A bubble of parchment with a tail that points at whoever is speaking, on its left

const TAIL := Vector2(54, 40)
const PADDING := 30
const CORNER := 34
const EDGE := 4
## How far down the tail starts
const TAIL_TOP := 70.0

## Whether somebody is speaking, and it isn't just a note
var has_tail := true:
	set(value):
		has_tail = value
		queue_redraw()

var _back := StyleBoxFlat.new()


func _init() -> void:
	_back.bg_color = CandlelitStyles.PARCHMENT
	_back.border_color = CandlelitStyles.INK
	_back.set_border_width_all(EDGE)
	_back.set_corner_radius_all(CORNER)
	_back.shadow_color = MapPainter.SHADOW
	_back.shadow_size = 8
	for side: StringName in [&"left", &"right", &"top", &"bottom"]:
		add_theme_constant_override("margin_" + side, PADDING)


func _draw() -> void:
	draw_style_box(_back, Rect2(Vector2.ZERO, size))
	if not has_tail:
		return
	var root := Vector2(EDGE, TAIL_TOP)
	var tip := root + Vector2(-TAIL.x, TAIL.y * 0.9)
	# The fill covers the edge of the bubble between both ends of the tail
	draw_colored_polygon(
		[root + Vector2(3, 0), tip, root + Vector2(3, TAIL.y)], CandlelitStyles.PARCHMENT
	)
	draw_polyline(
		[root + Vector2(-2, 0), tip, root + Vector2(-2, TAIL.y)], CandlelitStyles.INK, EDGE, true
	)
