class_name BubbleStallView
extends StallView

## The stall without any windows: the visitor speaks in a bubble, the goods wait in an open bag,
## and the player drags one onto the cloth to offer it. A click on it does the same.

const BUBBLE_AT := Vector2(0.45, 0.16)
const BUBBLE_WIDTH := 640.0
const REPLY_HEIGHT := 54.0
## The part of the cloth to offer things on: left, top in the painting, right and bottom
const CLOTH_AREA: Array[float] = [0.10, 0.775, 0.56, 0.97]
## The inside of the bag
const LINING := Color("6f4220")
const ICON_SIZE := 108.0
const BAG_MARGIN := 24.0
const BAG_COLUMNS := 4
const TILE := Vector2(140, 156)
## The part of a tile left for the names of the enchantments
const NAMES_HEIGHT := 56.0
const MOVE_SECONDS := 0.3
const POP_SECONDS := 0.22
const INVITE := "Drag something here to offer it, or click it in your bag"
const INVITE_COLOUR := Color(CandlelitStyles.PARCHMENT, 0.75)
const LIT_COLOUR := CandlelitStyles.BRIGHT_GOLD

var _bubble: SpeechBubble
var _replies: HBoxContainer
var _cloth: Control
var _invite: Label
var _bag: PanelContainer
var _bag_title: Label
var _tiles: GridContainer
var _dragged: CarriedGoods
var _last_speech := ""


func _ready() -> void:
	_build_bubble()
	_build_cloth()
	_build_bag()
	resized.connect(_lay_out)
	_lay_out()


func refresh() -> void:
	CandlelitStyles.clear(words)
	CandlelitStyles.add_label(words, title(), CandlelitStyles.INK_HEADING_LABEL)
	if not calling().is_empty():
		CandlelitStyles.add_label(words, calling(), CandlelitStyles.INK_SOFT_LABEL)
	CandlelitStyles.add_text(words, speech(), CandlelitStyles.INK_LABEL)
	if not outcome().is_empty():
		CandlelitStyles.add_text(words, outcome(), CandlelitStyles.INK_SOFT_LABEL)
	CandlelitStyles.clear(_replies)
	add_replies(_replies, REPLY_HEIGHT, CandlelitStyles.INK_BUTTON)
	if speech() != _last_speech:
		_last_speech = speech()
		_pop()
	_invite.visible = can_offer() and not stall.wares().is_empty()
	_build_tiles()
	_cloth.queue_redraw()


func _lay_out() -> void:
	var top := painted(CLOTH_AREA[1])
	place(
		_cloth,
		Rect2(CLOTH_AREA[0], top, CLOTH_AREA[2] - CLOTH_AREA[0], CLOTH_AREA[3] - top)
	)


func show_offer(carried: CarriedGoods, is_bought: bool) -> void:
	if not Settings.interface.eases_panels:
		return
	var picture := CandlelitStyles.add_picture(
		self, carried.goods.icon, Vector2.ONE * ICON_SIZE
	)
	picture.size = Vector2.ONE * ICON_SIZE
	picture.position = _cloth.position + (_cloth.size - picture.size) / 2.0
	var tween := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tween.tween_interval(MOVE_SECONDS)
	var to := Vector2(size.x * figure_area().get_center().x, size.y * 0.55) - picture.size / 2.0
	if not is_bought:
		to = _bag.position + Vector2(_bag.size.x / 2.0, 0.0) - Vector2(ICON_SIZE / 2.0, 0.0)
	tween.tween_property(picture, ^"position", to, MOVE_SECONDS)
	tween.parallel().tween_property(picture, ^"modulate:a", 0.0, MOVE_SECONDS)
	tween.tween_callback(picture.queue_free)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and _dragged != null:
		_dragged = null
		_build_tiles()
		_cloth.queue_redraw()


## The bubble comes up where it is, so it can be read at once
func _pop() -> void:
	if not Settings.interface.eases_panels:
		return
	_bubble.offset_transform_enabled = true
	_bubble.offset_transform_visual_only = true
	_bubble.offset_transform_pivot_ratio = Vector2(0.0, 0.3)
	_bubble.offset_transform_scale = Vector2.ONE * 0.94
	_bubble.modulate.a = 0.0
	var tween := create_tween().set_parallel()
	tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_bubble, ^"offset_transform_scale", Vector2.ONE, POP_SECONDS)
	tween.tween_property(_bubble, ^"modulate:a", 1.0, POP_SECONDS / 2.0)


func _build_bubble() -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.anchor_left = BUBBLE_AT.x
	column.anchor_right = BUBBLE_AT.x
	column.anchor_top = BUBBLE_AT.y
	column.anchor_bottom = BUBBLE_AT.y
	column.custom_minimum_size.x = BUBBLE_WIDTH
	add_child(column)
	_bubble = SpeechBubble.new()
	column.add_child(_bubble)
	words = VBoxContainer.new()
	words.add_theme_constant_override("separation", 6)
	_bubble.add_child(words)
	_replies = HBoxContainer.new()
	column.add_child(_replies)


func _build_cloth() -> void:
	_cloth = Control.new()
	add_child(_cloth)
	_cloth.draw.connect(_draw_cloth)
	_cloth.set_drag_forwarding(Callable(), _can_drop, _drop)
	_invite = CandlelitStyles.add_label(_cloth, INVITE, CandlelitStyles.SOFT_LABEL)
	_invite.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_invite.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_invite.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_invite.add_theme_color_override("font_color", CandlelitStyles.PARCHMENT)


func _draw_cloth() -> void:
	if not can_offer() or stall.wares().is_empty():
		return
	var box := Rect2(Vector2.ZERO, _cloth.size).grow(-6.0)
	var colour := LIT_COLOUR if _dragged != null else INVITE_COLOUR
	if _dragged != null:
		_cloth.draw_rect(box, Color(LIT_COLOUR, 0.16))
	var corners: PackedVector2Array = [
		box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)
	]
	for i in 4:
		_cloth.draw_dashed_line(corners[i], corners[(i + 1) % 4], colour, 3.0, 14.0, true, true)


func _build_bag() -> void:
	_bag = PanelContainer.new()
	var leather := StyleBoxFlat.new()
	leather.bg_color = KeepsakesView.LEATHER
	leather.border_color = CandlelitStyles.INK
	leather.set_border_width_all(4)
	leather.set_corner_radius_all(20)
	leather.set_content_margin_all(16)
	leather.shadow_color = MapPainter.SHADOW
	leather.shadow_size = 10
	_bag.add_theme_stylebox_override("panel", leather)
	_bag.set_anchors_and_offsets_preset(
		Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, int(BAG_MARGIN)
	)
	_bag.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_bag.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_bag)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	_bag.add_child(box)
	_bag_title = CandlelitStyles.add_label(box, "", &"")
	_bag_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_tiles = GridContainer.new()
	_tiles.columns = BAG_COLUMNS
	box.add_child(_tiles)


func _build_tiles() -> void:
	CandlelitStyles.clear(_tiles)
	var wares := stall.wares()
	_describe(null)
	for carried in wares:
		_add_tile(carried)
	for i in BAG_COLUMNS - wares.size():
		var empty := Panel.new()
		empty.custom_minimum_size = Vector2(_big(TILE.x), _big(TILE.y))
		var back := StyleBoxFlat.new()
		back.bg_color = LINING
		back.set_corner_radius_all(10)
		empty.add_theme_stylebox_override("panel", back)
		_tiles.add_child(empty)


func _add_tile(carried: CarriedGoods) -> void:
	var tile := CandlelitStyles.add_button(
		_tiles, "", offer.bind(carried), CandlelitStyles.SLIP_BUTTON
	)
	tile.custom_minimum_size = Vector2(_big(TILE.x), _big(TILE.y))
	tile.disabled = not can_offer()
	tile.mouse_entered.connect(_describe.bind(carried))
	tile.mouse_exited.connect(_describe.bind(null))
	tile.set_drag_forwarding(_drag.bind(carried), Callable(), Callable())
	if can_offer():
		tile.mouse_default_cursor_shape = Control.CURSOR_DRAG
	if carried == _dragged:
		tile.modulate.a = 0.4
	var picture := CandlelitStyles.add_picture(tile, carried.goods.icon, Vector2.ZERO)
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, 0, 7)
	picture.offset_bottom = -_big(NAMES_HEIGHT)
	var label := CandlelitStyles.add_text(
		tile, carried.enchantments_text(), CandlelitStyles.INK_SOFT_LABEL
	)
	label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	label.offset_top = -_big(NAMES_HEIGHT)
	label.add_theme_constant_override("line_spacing", -4)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.max_lines_visible = 2
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE


## Says what the mouse is on, in the place of the title
func _describe(carried: CarriedGoods) -> void:
	if carried != null:
		_bag_title.text = (
			"%s. %s" % [carried.describe(), price_text(stall.session, carried)]
		)
	elif stall.wares().is_empty():
		_bag_title.text = "You have nothing to sell yet"
	else:
		_bag_title.text = "Your goods"


func _drag(_at: Vector2, carried: CarriedGoods) -> Variant:
	if not can_offer():
		return null
	_dragged = carried
	_cloth.queue_redraw()
	var holder := Control.new()
	var picture := CandlelitStyles.add_picture(
		holder, carried.goods.icon, Vector2.ONE * ICON_SIZE
	)
	picture.position = -Vector2.ONE * ICON_SIZE / 2.0
	_tiles.set_drag_preview(holder)
	return carried


func _can_drop(_at: Vector2, data: Variant) -> bool:
	return data is CarriedGoods and can_offer()


func _drop(_at: Vector2, data: Variant) -> void:
	offer(data)
