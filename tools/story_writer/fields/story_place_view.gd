@tool
class_name StoryPlaceView
extends StoryFieldView

## Where something is: a small piece of the map with a pin, which opens the whole map

const HEIGHT := 92.0
## Map units shown across
const SHOWN := 620.0

var _button: Button


func refresh() -> void:
	_button.queue_redraw()


func take_focus() -> void:
	desk.wants_map.emit(thing)


func _build() -> void:
	_button = StoryLook.button(self, "", take_focus, StoryLook.CHIP_BUTTON)
	_button.custom_minimum_size = Vector2(150, HEIGHT)
	_button.clip_contents = true
	_button.tooltip_text = "Show it on the map"
	_button.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_button.draw.connect(_draw_map)


func _draw_map() -> void:
	var town := desk.world().town
	var at: Vector2 = value()
	var size := _button.size - Vector2.ONE * 6.0
	var shown := Vector2(SHOWN, SHOWN * size.y / size.x)
	var corner := (at - shown * Vector2(0.5, 0.6)).clamp(Vector2.ZERO, town.terrain.size - shown)
	var to_picture := town.map.get_size() / town.terrain.size
	_button.draw_texture_rect_region(
		town.map, Rect2(Vector2.ONE * 3.0, size), Rect2(corner * to_picture, shown * to_picture)
	)
	var tip := (at - corner) * size.x / SHOWN + Vector2.ONE * 3.0
	_button.draw_circle(tip, 8.0, CandlelitStyles.INK, true, -1.0, true)
	_button.draw_circle(tip, 5.5, CandlelitStyles.BRIGHT_GOLD, true, -1.0, true)
