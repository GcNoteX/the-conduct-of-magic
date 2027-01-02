@tool
class_name LookPicker
extends VBoxContainer

## Picks a line style: the whole look at once, or only the threads, loose ends, nodes or middle.
## Every tile is drawn in the enchantment's own colours.

signal picked(look: EnchantmentLook, parts: Array[EnchantmentLook.Part])

const TABS: Array[String] = ["Everything", "Threads", "Loose ends", "Nodes", "Middle"]
const TILE := Vector2(145, 88)

var _library: WorkshopLibrary
var _item: WorkshopItem
var _tab := 0
var _tiles: HFlowContainer
var _looks: Array[EnchantmentLook] = []


func _init(library: WorkshopLibrary) -> void:
	_library = library


func _ready() -> void:
	var tabs := WorkshopStyle.add_flow(self, 6)
	for button in WorkshopStyle.add_choices(tabs, TABS, _tab, _on_tab):
		button.add_theme_font_size_override("font_size", int(WorkshopStyle.px(18)))
	var scroll := WorkshopStyle.add_scroll(self, 0)
	_tiles = WorkshopStyle.add_flow(scroll, 6)


func refresh(item: WorkshopItem) -> void:
	_item = item
	_looks.clear()
	for other in _library.of_kind(WorkshopItem.Kind.ENCHANTMENT):
		# Only what is saved: a draft's style would change while it is being picked
		if other.saved != null:
			_looks.append(EnchantmentLook.of_shape(other.saved))
	_looks.append_array(LookBook.simple(_library.node_types))
	_build()


func _on_tab(index: int) -> void:
	_tab = index
	_build()


func _parts() -> Array[EnchantmentLook.Part]:
	var out: Array[EnchantmentLook.Part] = []
	if _tab == 0:
		out.assign(EnchantmentLook.Part.values())
	else:
		out.append((_tab - 1) as EnchantmentLook.Part)
	return out


func _build() -> void:
	CandlelitStyles.clear(_tiles)
	if _item == null:
		return
	var parts := _parts()
	# Styles that look alike here are shown once
	var shown: Array[String] = []
	for look in _looks:
		var signature := look.signature(parts)
		if signature in shown:
			continue
		shown.append(signature)
		var is_bare := parts == [EnchantmentLook.Part.MIDDLE] and look.heart_art == null
		_add_tile(look, parts, "Nothing" if is_bare else look.display_name)


func _add_tile(look: EnchantmentLook, parts: Array[EnchantmentLook.Part], words: String) -> void:
	var button := CandlelitStyles.add_button(
		_tiles, "", func() -> void: picked.emit(look, parts), WorkshopStyle.PICK_BUTTON
	)
	button.toggle_mode = true
	button.button_pressed = _worn(look, parts)
	button.custom_minimum_size = WorkshopStyle.size(TILE.x, TILE.y)
	button.tooltip_text = words
	var column := WorkshopStyle.add_column(button, 0)
	column.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, int(WorkshopStyle.px(4))
	)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var picture := Control.new()
	picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.draw.connect(_draw_sample.bind(picture, _sample(look, parts)))
	column.add_child(picture)
	var label := WorkshopStyle.add_small(column, words)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_font_size_override("font_size", int(WorkshopStyle.px(15)))


func _worn(look: EnchantmentLook, parts: Array[EnchantmentLook.Part]) -> bool:
	return parts.all(
		func(part: EnchantmentLook.Part) -> bool: return look.is_worn_by(_item.draft, part)
	)


## A tiny enchantment wearing what the real one would after picking this tile
func _sample(look: EnchantmentLook, parts: Array[EnchantmentLook.Part]) -> EnchantmentShape:
	var out := EnchantmentShape.new()
	EnchantmentLook.of_shape(_item.draft).dress(out, _all_parts())
	look.dress(out, parts)
	out.colour = _item.draft.colour
	out.glow = _item.draft.glow
	var plain := _library.plain()
	ShapeEditing.add_thread(out, Vector2i(0, 0), Vector2i(1, 0), plain)
	if EnchantmentLook.Part.MIDDLE in parts and (out.heart_art != null or parts.size() == 1):
		ShapeEditing.add_thread(out, Vector2i(1, 0), Vector2i(0, 1), plain)
		ShapeEditing.add_thread(out, Vector2i(0, 1), Vector2i(0, 0), plain)
	return out


func _draw_sample(picture: Control, sample: EnchantmentShape) -> void:
	var is_tall := sample.cells.size() > 2
	var unit := picture.size.x / 2.2
	if is_tall:
		unit = minf(picture.size.x / 3.4, picture.size.y / 1.9)
	# The middle of the thread, or of the triangle it is the bottom of
	var middle := Vector2(0.5, -0.33) if is_tall else Vector2(0.5, 0.0)
	var painter := EnchantmentPainter.new(picture, picture.size / 2.0 - middle * unit, unit)
	painter.enchantment(PlacedEnchantment.create(sample, 0, Vector2i.ZERO))


func _all_parts() -> Array[EnchantmentLook.Part]:
	var out: Array[EnchantmentLook.Part] = []
	out.assign(EnchantmentLook.Part.values())
	return out
