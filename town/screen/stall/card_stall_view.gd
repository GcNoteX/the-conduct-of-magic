class_name CardStallView
extends StallView

## The layout the stall started with: a sheet of parchment with the talk on the right, and the
## goods as cards on the table

const SPEECH_AREA := Rect2(0.50, 0.17, 0.44, 0.42)
const GOODS_TOP := 0.74
const GOODS_BOTTOM := 18.0
const TILE_SIZE := Vector2(196, 232)
const REPLY_HEIGHT := 56.0

var _goods: HBoxContainer


func _ready() -> void:
	var sheet := PanelContainer.new()
	sheet.theme_type_variation = CandlelitStyles.PARCHMENT_PANEL
	add_child(sheet)
	place(sheet, SPEECH_AREA)
	words = VBoxContainer.new()
	words.add_theme_constant_override("separation", 14)
	sheet.add_child(words)
	_goods = HBoxContainer.new()
	_goods.alignment = BoxContainer.ALIGNMENT_CENTER
	_goods.add_theme_constant_override("separation", 14)
	_goods.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_goods.anchor_top = GOODS_TOP
	_goods.offset_bottom = -GOODS_BOTTOM
	_goods.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_goods)


## The name stays at the top and the answers at the bottom, so neither moves as the talk changes
func refresh() -> void:
	CandlelitStyles.clear(words)
	CandlelitStyles.add_label(words, title(), CandlelitStyles.INK_HEADING_LABEL)
	if not calling().is_empty():
		CandlelitStyles.add_label(words, calling(), CandlelitStyles.INK_SOFT_LABEL)
	var middle := VBoxContainer.new()
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.add_theme_constant_override("separation", 14)
	words.add_child(middle)
	CandlelitStyles.add_text(middle, speech(), CandlelitStyles.INK_LABEL)
	if not outcome().is_empty():
		CandlelitStyles.add_text(
			middle,
			outcome(),
			(
				CandlelitStyles.INK_HEADING_LABEL
				if stall.price_paid > 0
				else CandlelitStyles.INK_SOFT_LABEL
			)
		)
	if not reason().is_empty():
		CandlelitStyles.add_text(middle, reason(), CandlelitStyles.INK_SOFT_LABEL)
	var replies := VBoxContainer.new()
	words.add_child(replies)
	add_replies(replies, REPLY_HEIGHT, CandlelitStyles.INK_BUTTON)
	_build_goods()


func news_margins() -> Vector4:
	return Vector4(0.0, 0.0, 0.0, size.y * (1.0 - GOODS_TOP))


func _build_goods() -> void:
	CandlelitStyles.clear(_goods)
	var wares := stall.wares()
	var gap := _goods.get_theme_constant("separation")
	var widest := (size.x + gap) / maxi(wares.size(), 1) - gap
	for carried in wares:
		var tile := CandlelitStyles.add_button(
			_goods, "", offer.bind(carried), CandlelitStyles.INK_BUTTON
		)
		tile.custom_minimum_size = Vector2(minf(_big(TILE_SIZE.x), widest), TILE_SIZE.y)
		tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tile.disabled = not can_offer()
		tile.tooltip_text = hint_for(carried)
		var box := VBoxContainer.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_theme_constant_override("separation", 2)
		box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, 0, 12)
		tile.add_child(box)
		# The picture gives way to larger text
		var picture := CandlelitStyles.add_picture(box, carried.goods.icon, Vector2.ZERO)
		picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
		for line: Array in [
			[carried.goods.display_name, &""],
			[carried.enchantments_text(), CandlelitStyles.SOFT_LABEL],
			[price_text(stall.session, carried), CandlelitStyles.SOFT_LABEL],
		]:
			var label := CandlelitStyles.add_text(box, line[0], line[1])
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.mouse_filter = Control.MOUSE_FILTER_IGNORE
