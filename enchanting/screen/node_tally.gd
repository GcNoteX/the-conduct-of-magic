class_name NodeTally
extends Control

## How many nodes of each type an enchantment needs, as the marks seen on the board and a number

const ICON := 30.0
const FONT_SIZE := 21
const GAP := 14.0
## A node's tile is about a third of a thread wide
const UNIT := ICON / 0.34

var ink := CandlelitStyles.CREAM

var _counts: Dictionary[NodeType, int] = {}


func _init(shape: EnchantmentShape) -> void:
	_counts = PlacementFinder.count_types(shape.types)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _get_minimum_size() -> Vector2:
	var width := 0.0
	for type in _counts:
		width += ICON + 6.0 + _width_of(str(_counts[type])) + GAP
	return Vector2(width - GAP, ICON + 4.0)


func _draw() -> void:
	var at := Vector2((size.x - get_minimum_size().x) / 2.0, size.y / 2.0)
	var font := get_theme_default_font()
	for type in _counts:
		var centre := at + Vector2(ICON / 2.0, 0.0)
		EnchantmentPainter.new(self, centre, UNIT).node(Vector2i.ZERO, type)
		at.x += ICON + 6.0
		var text := str(_counts[type])
		var baseline := Vector2(at.x, at.y + _font_size() * 0.36)
		draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size(), ink)
		at.x += _width_of(text) + GAP


func _width_of(text: String) -> float:
	var font := get_theme_default_font()
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size()).x


func _font_size() -> int:
	return roundi(FONT_SIZE * Settings.get_text_scale())
