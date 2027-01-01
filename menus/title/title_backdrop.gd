class_name TitleBackdrop
extends Control

## Draws a TitlePicture over the whole screen, with its flames, threads, clouds and steam moving

## How far clouds go to each side, and steam goes up, in pixels of the picture
const DRIFT := 14.0
const DRIFT_SECONDS := 40.0
const RISE := 12.0
const RISE_SECONDS := 7.0
const GLOW_SECONDS := 5.0
## The faintest that threads and flames get
const GLOW_LEAST := 0.72
const FLICKER_LEAST := 0.82

var picture: TitlePicture:
	set(value):
		picture = value
		queue_redraw()

var _time := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _process(delta: float) -> void:
	if not EnchantingOptions.less_motion():
		_time += delta
		queue_redraw()


func _draw() -> void:
	if picture == null:
		return
	draw_set_transform_matrix(_to_screen())
	draw_texture_rect(picture.back, Rect2(Vector2.ZERO, TitlePicture.SIZE), false)
	for layer in picture.layers:
		var at := layer.position + offset_of(layer.motion, _time)
		draw_texture(layer.texture, at, Color(Color.WHITE, strength_of(layer.motion, _time)))


## Where the menu goes on the screen
func menu_area() -> Rect2:
	return _to_screen() * picture.menu_area


static func offset_of(motion: TitleLayer.Motion, time: float) -> Vector2:
	match motion:
		TitleLayer.Motion.DRIFT:
			return Vector2(DRIFT * sin(time * TAU / DRIFT_SECONDS), 0.0)
		TitleLayer.Motion.RISE:
			return Vector2(0.0, -RISE * fposmod(time / RISE_SECONDS, 1.0))
	return Vector2.ZERO


static func strength_of(motion: TitleLayer.Motion, time: float) -> float:
	match motion:
		TitleLayer.Motion.GLOW:
			return lerpf(1.0, GLOW_LEAST, 0.5 - 0.5 * cos(time * TAU / GLOW_SECONDS))
		TitleLayer.Motion.FLICKER:
			# Waves that never line up look like a flame
			var wave := sin(time * 7.3) * 0.5 + sin(time * 12.1) * 0.3 + sin(time * 3.1) * 0.2
			return lerpf(FLICKER_LEAST, 1.0, 0.5 + 0.5 * wave)
		TitleLayer.Motion.RISE:
			return sin(fposmod(time / RISE_SECONDS, 1.0) * PI)
	return 1.0


## The picture covers the screen, whatever its shape
func _to_screen() -> Transform2D:
	var zoom := maxf(size.x / TitlePicture.SIZE.x, size.y / TitlePicture.SIZE.y)
	var at := (size - TitlePicture.SIZE * zoom) / 2.0
	return Transform2D(0.0, Vector2(zoom, zoom), 0.0, at)
