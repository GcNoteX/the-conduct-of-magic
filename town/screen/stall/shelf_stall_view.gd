class_name ShelfStallView
extends StallView

## A compact stall: the goods on a shelf down the right side, one line each, with sorting, and
## the talk in a strip along the bottom, so most of the picture stays free

const SHELF_WIDTH := 430.0
const STRIP_MARGIN := 28.0
const STRIP_HEIGHT := 190.0
const REPLIES_WIDTH := 320.0
const REPLY_HEIGHT := 52.0
const ROW_HEIGHT := 84.0
const ROW_MARGIN := 10
const ICON_SIZE := Vector2(60, 60)
const SEE_THROUGH := 0.97

var _ledger := HudLedger.new()
var _order_button: Button
var _rows: VBoxContainer
var _replies: VBoxContainer
var _shelf: PanelContainer
var _strip: PanelContainer


func _ready() -> void:
	_build_shelf()
	_build_strip()
	Settings.changed.connect(_lay_out)
	_lay_out()
	_ledger.changed.connect(_build_rows)


func refresh() -> void:
	if _ledger.session != stall.session:
		_ledger.show_session(stall.session)
	CandlelitStyles.clear(words)
	var top := HBoxContainer.new()
	words.add_child(top)
	CandlelitStyles.add_label(top, title(), CandlelitStyles.HEADING_LABEL)
	CandlelitStyles.add_label(top, calling(), CandlelitStyles.SOFT_LABEL)
	CandlelitStyles.add_text(words, speech())
	if not outcome().is_empty():
		var line := CandlelitStyles.add_text(words, outcome(), CandlelitStyles.SOFT_LABEL)
		if stall.price_paid > 0:
			line.add_theme_color_override("font_color", CandlelitStyles.BRIGHT_GOLD)
	if not reason().is_empty():
		CandlelitStyles.add_text(words, reason(), CandlelitStyles.SOFT_LABEL)
	CandlelitStyles.clear(_replies)
	add_replies(_replies, REPLY_HEIGHT, &"")
	_build_rows()


func figure_area() -> Rect2:
	return _down_to_table(0.15, 0.10, 0.46)


func right_margin() -> float:
	return _big(SHELF_WIDTH)


func news_margins() -> Vector4:
	return Vector4(0.0, 0.0, right_margin(), _strip.get_combined_minimum_size().y + STRIP_MARGIN)


func _lay_out() -> void:
	_shelf.offset_left = -right_margin()
	_strip.offset_right = -right_margin() - STRIP_MARGIN


func _build_shelf() -> void:
	var shelf := PanelContainer.new()
	shelf.mouse_force_pass_scroll_events = false
	var back := StyleBoxFlat.new()
	back.bg_color = Color(CandlelitStyles.DUSK, SEE_THROUGH)
	back.border_color = BarView.EDGE_COLOUR
	back.border_width_left = 3
	back.set_content_margin_all(18)
	shelf.add_theme_stylebox_override("panel", back)
	shelf.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	add_child(shelf)
	_shelf = shelf
	var box := VBoxContainer.new()
	shelf.add_child(box)
	var top := HBoxContainer.new()
	box.add_child(top)
	var heading := CandlelitStyles.add_label(top, "Your goods", CandlelitStyles.HEADING_LABEL)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_order_button = CandlelitStyles.add_button(
		top, "", _ledger.cycle_order, CandlelitStyles.SMALL_BUTTON
	)
	_order_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 8)
	scroll.add_child(_rows)


func _build_strip() -> void:
	var strip := PanelContainer.new()
	var back := StyleBoxFlat.new()
	back.bg_color = Color(CandlelitStyles.DUSK, SEE_THROUGH)
	back.border_color = BarView.EDGE_COLOUR
	back.set_border_width_all(2)
	back.set_corner_radius_all(14)
	back.content_margin_left = 26
	back.content_margin_right = 20
	back.content_margin_top = 14
	back.content_margin_bottom = 14
	strip.add_theme_stylebox_override("panel", back)
	strip.custom_minimum_size.y = STRIP_HEIGHT
	strip.set_anchors_and_offsets_preset(
		Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, int(STRIP_MARGIN)
	)
	strip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(strip)
	_strip = strip
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)
	strip.add_child(row)
	words = VBoxContainer.new()
	words.add_theme_constant_override("separation", 6)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	_replies = VBoxContainer.new()
	_replies.custom_minimum_size.x = REPLIES_WIDTH
	# From the bottom up, so the answers stay where they are while the strip grows
	_replies.alignment = BoxContainer.ALIGNMENT_END
	row.add_child(_replies)


func _build_rows() -> void:
	CandlelitStyles.clear(_rows)
	_order_button.text = HudLedger.ORDER_NAMES[Settings.interface.bag_order]
	var wares := _ledger.items().filter(func(c: CarriedGoods) -> bool: return c.design != null)
	if wares.is_empty():
		CandlelitStyles.add_text(_rows, "Nothing enchanted to sell.", CandlelitStyles.SOFT_LABEL)
	for carried: CarriedGoods in wares:
		_add_row(carried)


func _add_row(carried: CarriedGoods) -> void:
	var button := CandlelitStyles.add_button(
		_rows, "", offer.bind(carried), CandlelitStyles.SMALL_BUTTON
	)
	button.disabled = not can_offer()
	button.tooltip_text = hint_for(carried)
	button.custom_minimum_size.y = ROW_HEIGHT
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, ROW_MARGIN
	)
	button.add_child(row)
	CandlelitStyles.add_picture(row, carried.goods.icon, ICON_SIZE)
	var text := VBoxContainer.new()
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_theme_constant_override("separation", 0)
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	CandlelitStyles.add_label(text, carried.goods.display_name)
	for line: String in [carried.enchantments_text(), price_text(stall.session, carried)]:
		var label := CandlelitStyles.add_text(text, line, CandlelitStyles.SOFT_LABEL)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grow_with(button, row, ROW_MARGIN)
