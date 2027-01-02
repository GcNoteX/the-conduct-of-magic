class_name CandleGauge
extends Control

## A candle that gets shorter as the player gets tired, standing in the candlestick

const TALLEST := 74.0
const SHORTEST := 7.0
const WIDTH := 24.0
## Where the candle stands, as parts of the picture
const FOOT := Vector2(0.5, 0.765)
const OUTLINE := 4.0
const WAX := Color("fbf0d3")
const WAX_SHADE := Color("dcc597")
const FLAME := Color("ff9d3c")
const FLAME_HEART := Color("ffe9a3")
## Times the flame wavers each second
const WAVERING := 0.9

## From 0 to 1
var level := 1.0:
	set(value):
		level = clampf(value, 0.0, 1.0)
		queue_redraw()

var _time := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
	if is_visible_in_tree() and level > 0.0 and Settings.interface.eases_panels:
		_time += delta
		queue_redraw()


func _draw() -> void:
	var foot := size * FOOT
	var height := lerpf(SHORTEST, TALLEST, level)
	var body := Rect2(foot - Vector2(WIDTH / 2.0, height), Vector2(WIDTH, height))
	draw_rect(body.grow(OUTLINE), CandlelitStyles.INK)
	draw_rect(body, WAX)
	var shade := body
	shade.position.x += WIDTH * 0.62
	shade.size.x = WIDTH * 0.38
	draw_rect(shade, WAX_SHADE)
	if height > 26.0:
		# A drip down the side
		draw_rect(Rect2(body.position + Vector2(4, 0), Vector2(5, 15)), WAX_SHADE)
		draw_circle(body.position + Vector2(6.5, 15), 2.5, WAX_SHADE, true, -1.0, true)
	var wick := Vector2(foot.x, body.position.y - OUTLINE)
	draw_line(wick, wick - Vector2(0, 7), CandlelitStyles.INK, 3.0, true)
	if level > 0.0:
		_draw_flame(wick - Vector2(0, 4))


func _draw_flame(at: Vector2) -> void:
	var sway := sin(_time * TAU * WAVERING) * 1.6 + sin(_time * TAU * WAVERING * 2.3) * 0.7
	for layer: Array in [
		[17.0, 1.0, CandlelitStyles.INK], [13.0, 0.84, FLAME], [7.0, 0.5, FLAME_HEART]
	]:
		var half: float = layer[0] / 2.0
		var tall: float = 30.0 * layer[1]
		var points: PackedVector2Array = []
		for i in 21:
			var turn := PI * i / 10.0
			# A drop: round at the bottom and pointed at the top
			var y := (1.0 - cos(turn)) / 2.0
			points.append(
				at + Vector2(sin(turn) * half * pow(1.0 - y, 0.55) * 1.35 + sway * y, -y * tall)
			)
		draw_colored_polygon(points, layer[2])
