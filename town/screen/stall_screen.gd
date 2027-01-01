@tool
class_name StallScreen
extends Control

## The player's stall, seen from behind the table: who has come by, what they say, and everything
## that is for sale. The rules are in StallSession.

signal packed_up

## Game minutes that pass each second while waiting for somebody
const WAITING_SPEED := 14.0
const STATUS_WIDTH := 340.0
const MARGIN := 36.0
## Where the customer stands, as parts of the screen
const FIGURE_AREA := Rect2(0.08, 0.10, 0.40, 0.66)
const SPEECH_AREA := Rect2(0.50, 0.17, 0.44, 0.42)
const GOODS_TOP := 0.74
const TILE_SIZE := Vector2(196, 232)
const ICON_HEIGHT := 92.0
const ARRIVE_SECONDS := 0.45
const ARRIVE_FROM := 90.0
const NIGHT_COLOUR := Color(0.13, 0.11, 0.36, 0.55)

@export var table: Texture2D

var stall: StallSession

var _backdrop: TextureRect
var _night: ColorRect
var _figure: TextureRect
var _status: TownStatus
var _words: VBoxContainer
var _goods: HBoxContainer
var _shown_visitor: VisitorNeed
var _arriving: Tween


func _ready() -> void:
	theme = CandlelitStyles.THEME
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop = _add_painting()
	_night = ColorRect.new()
	_night.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_night.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_night)
	_figure = CandlelitStyles.add_picture(self, null, Vector2.ZERO)
	_place(_figure, FIGURE_AREA)
	_figure.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_add_painting().texture = table
	_build_speech()
	_goods = HBoxContainer.new()
	_goods.alignment = BoxContainer.ALIGNMENT_CENTER
	_goods.add_theme_constant_override("separation", 14)
	_goods.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_goods.anchor_top = GOODS_TOP
	_goods.offset_bottom = -MARGIN / 2.0
	add_child(_goods)
	var corner := PanelContainer.new()
	corner.custom_minimum_size.x = STATUS_WIDTH
	corner.position = Vector2(MARGIN, MARGIN)
	add_child(corner)
	_status = TownStatus.new()
	corner.add_child(_status)
	var leave := CandlelitStyles.add_button(
		self, "Pack up", packed_up.emit, CandlelitStyles.LEAVE_BUTTON
	)
	leave.custom_minimum_size = Vector2(190, 60)
	leave.set_anchors_and_offsets_preset(
		Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, int(MARGIN)
	)
	leave.grow_horizontal = Control.GROW_DIRECTION_BEGIN


func open(session: TownSession, spot: StallSpot) -> void:
	stall = StallSession.new(session, spot)
	stall.changed.connect(_refresh)
	_backdrop.texture = spot.backdrop
	_status.show_session(session)
	_shown_visitor = null
	_refresh()


func _process(delta: float) -> void:
	if visible and stall != null and stall.phase == StallSession.Phase.WAITING:
		stall.pass_time(delta * WAITING_SPEED)
		_status.pass_time(TownClock.TICK)
		_show_light()


func _refresh() -> void:
	_status.refresh()
	_show_light()
	_show_visitor()
	CandlelitStyles.clear(_words)
	match stall.phase:
		StallSession.Phase.WAITING:
			_add_line("You wait for somebody to stop…", CandlelitStyles.INK_SOFT_LABEL)
		StallSession.Phase.EMPTY:
			_build_empty()
		_:
			_build_talk()
	_build_goods()


func _show_light() -> void:
	_night.color = NIGHT_COLOUR
	_night.color.a *= TownClock.darkness(stall.session.run.minutes)


func _show_visitor() -> void:
	if stall.visitor == _shown_visitor:
		return
	_shown_visitor = stall.visitor
	_figure.visible = stall.visitor != null
	if stall.visitor == null:
		return
	_figure.texture = stall.visitor.person.figure
	if _arriving != null:
		_arriving.kill()
	_place(_figure, FIGURE_AREA)
	var there := _figure.position.x
	_figure.position.x = there - ARRIVE_FROM
	_figure.modulate.a = 0.0
	_arriving = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_arriving.tween_property(_figure, "position:x", there, ARRIVE_SECONDS)
	_arriving.tween_property(_figure, "modulate:a", 1.0, ARRIVE_SECONDS)


func _build_empty() -> void:
	CandlelitStyles.add_label(_words, stall.spot.display_name, CandlelitStyles.INK_HEADING_LABEL)
	if not stall.is_open():
		_add_line("Everybody has gone home. Come back in the morning.")
		return
	if stall.is_quiet:
		_add_line(
			"Nobody came by. Other people pass in the morning, the afternoon and the evening."
		)
	elif stall.wares().is_empty():
		_add_line(
			(
				"You have nothing enchanted to sell. You can still hear what people need, and"
				+ " write it down for next time."
			)
		)
	else:
		_add_line("Your things are laid out. When somebody stops, listen, then offer them one.")
	_add_gold_button("Wait for somebody", stall.wait)


func _build_talk() -> void:
	var person := stall.visitor.person
	CandlelitStyles.add_label(_words, person.display_name, CandlelitStyles.INK_HEADING_LABEL)
	CandlelitStyles.add_label(_words, person.calling, CandlelitStyles.INK_SOFT_LABEL)
	_add_line("“%s”" % stall.speech)
	if stall.price_paid > 0:
		CandlelitStyles.add_label(
			_words, "Sold for %d gold" % stall.price_paid, CandlelitStyles.INK_HEADING_LABEL
		)
	elif stall.request != null:
		_add_line(
			"You wrote down: %s." % stall.visitor.wanted.describe(), CandlelitStyles.INK_SOFT_LABEL
		)
	if stall.phase == StallSession.Phase.TALKING:
		_add_ink_button("I don’t have that", stall.say_no)
		return
	if stall.can_write_down:
		_add_ink_button("Write it down", stall.write_down)
	if stall.can_wait():
		_add_gold_button("Wait for somebody else", stall.wait)


func _build_goods() -> void:
	CandlelitStyles.clear(_goods)
	for carried in stall.wares():
		var tile := CandlelitStyles.add_button(_goods, "", stall.offer.bind(carried))
		tile.theme_type_variation = CandlelitStyles.INK_BUTTON
		tile.custom_minimum_size = TILE_SIZE
		tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tile.disabled = stall.phase != StallSession.Phase.TALKING
		tile.tooltip_text = "Offer this" if not tile.disabled else ""
		var box := VBoxContainer.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_theme_constant_override("separation", 2)
		box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, 0, 12)
		tile.add_child(box)
		CandlelitStyles.add_picture(box, carried.goods.icon, Vector2(0, ICON_HEIGHT))
		for line: Array in [
			[carried.goods.display_name, &""],
			[carried.enchantments_text(), CandlelitStyles.SOFT_LABEL],
			["About %d gold" % stall.session.town.worth_of(carried), CandlelitStyles.SOFT_LABEL],
		]:
			var label := CandlelitStyles.add_text(box, line[0], line[1])
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _build_speech() -> void:
	var sheet := PanelContainer.new()
	sheet.theme_type_variation = CandlelitStyles.PARCHMENT_PANEL
	add_child(sheet)
	_place(sheet, SPEECH_AREA)
	_words = VBoxContainer.new()
	_words.alignment = BoxContainer.ALIGNMENT_CENTER
	_words.add_theme_constant_override("separation", 14)
	sheet.add_child(_words)


func _add_line(text: String, variation: StringName = CandlelitStyles.INK_LABEL) -> void:
	CandlelitStyles.add_text(_words, text, variation)


func _add_gold_button(text: String, action: Callable) -> void:
	var button := CandlelitStyles.add_button(_words, text, action, CandlelitStyles.GOLD_BUTTON)
	button.custom_minimum_size.y = 60


func _add_ink_button(text: String, action: Callable) -> void:
	var button := CandlelitStyles.add_button(_words, text, action, CandlelitStyles.INK_BUTTON)
	button.custom_minimum_size.y = 54


func _add_painting() -> TextureRect:
	var out := CandlelitStyles.add_picture(self, null, Vector2.ZERO)
	out.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	out.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return out


## Puts something on a part of the screen, given as fractions of it
func _place(thing: Control, area: Rect2) -> void:
	thing.anchor_left = area.position.x
	thing.anchor_top = area.position.y
	thing.anchor_right = area.end.x
	thing.anchor_bottom = area.end.y
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		thing.set_offset(side, 0.0)
