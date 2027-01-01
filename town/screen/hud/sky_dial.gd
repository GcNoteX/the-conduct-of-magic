class_name SkyDial
extends Control

## A window of sky that shows the time of day: the sun crosses it by day and the moon by night

const RADIUS := 84.0
const DIAL_SIZE := Vector2(RADIUS * 2.0 + 16.0, RADIUS + 16.0)
## The sun is up between these hours, and the moon for the rest
const SUNRISE := 5.5
const SUNSET := 20.5
const DAY_SKY := Color("8fc4d8")
const DUSK_SKY := Color("e8935a")
const NIGHT_SKY := Color("231a47")
const GROUND := Color("6f7f43")
const SUN := Color("ffd27a")
const MOON := Color("f6ebd6")
const ROUND := 32
const STARS: Array[Vector2] = [
	Vector2(-52, -34), Vector2(-26, -64), Vector2(8, -40), Vector2(34, -66), Vector2(58, -30)
]

## Minutes since midnight of day 1
var minutes := 0.0:
	set(value):
		minutes = value
		queue_redraw()


func _init() -> void:
	custom_minimum_size = DIAL_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var centre := Vector2(size.x / 2.0, RADIUS + 8.0)
	var dark := TownClock.darkness(minutes)
	var hour := fposmod(minutes, TownClock.DAY) / TownClock.HOUR
	draw_colored_polygon(_half_disc(centre, RADIUS + 8.0), CandlelitStyles.INK)
	draw_colored_polygon(_half_disc(centre, RADIUS + 4.0), CandlelitStyles.GOLD)
	draw_colored_polygon(_half_disc(centre, RADIUS), CandlelitStyles.INK)
	# Most of the colour of dawn and dusk is halfway between light and dark
	var sky := DAY_SKY.lerp(NIGHT_SKY, dark).lerp(DUSK_SKY, 4.0 * dark * (1.0 - dark) * 0.7)
	draw_colored_polygon(_half_disc(centre, RADIUS - 3.0), sky)
	for star in STARS:
		draw_circle(centre + star, 2.2, Color(MOON, dark), true, -1.0, true)
	var is_day := hour >= SUNRISE and hour < SUNSET
	var length := SUNSET - SUNRISE if is_day else 24.0 - (SUNSET - SUNRISE)
	var along := fposmod(hour - (SUNRISE if is_day else SUNSET), 24.0) / length
	var at := centre + Vector2(-cos(PI * along) * 58.0, -sin(PI * along) * 50.0 - 2.0)
	if is_day:
		_draw_sun(at)
	else:
		_draw_moon(at, sky)
	var hill: PackedVector2Array = []
	for i in ROUND + 1:
		var x := lerpf(-1.0, 1.0, i / float(ROUND))
		hill.append(centre + Vector2(x * (RADIUS - 4.0), -12.0 * (1.0 - x * x) - 1.0))
	hill.append(centre + Vector2(RADIUS - 4.0, 0))
	hill.append(centre + Vector2(-RADIUS + 4.0, 0))
	draw_colored_polygon(hill, GROUND.darkened(dark * 0.55))
	draw_polyline(hill.slice(0, ROUND + 1), CandlelitStyles.INK, 3.0, true)
	draw_rect(
		Rect2(centre + Vector2(-RADIUS - 8.0, -2.0), Vector2(RADIUS * 2.0 + 16.0, 8.0)),
		CandlelitStyles.INK
	)


func _draw_sun(at: Vector2) -> void:
	for i in 8:
		var ray := Vector2.from_angle(TAU * i / 8.0)
		draw_line(at + ray * 17.0, at + ray * 23.0, CandlelitStyles.INK, 4.0, true)
	draw_circle(at, 15.0, CandlelitStyles.INK, true, -1.0, true)
	draw_circle(at, 12.0, SUN, true, -1.0, true)


func _draw_moon(at: Vector2, sky: Color) -> void:
	draw_circle(at, 15.0, CandlelitStyles.INK, true, -1.0, true)
	draw_circle(at, 12.0, MOON, true, -1.0, true)
	draw_circle(at + Vector2(6, -3), 9.5, sky.darkened(0.2), true, -1.0, true)


func _half_disc(centre: Vector2, radius: float) -> PackedVector2Array:
	var out: PackedVector2Array = []
	for i in ROUND + 1:
		out.append(centre + Vector2.from_angle(PI + PI * i / ROUND) * radius)
	return out
