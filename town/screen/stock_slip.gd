class_name StockSlip
extends PanelContainer

## One thing for sale in a place, with a button that buys as many as the player buys at a time.
## It keeps its size whatever it says, so nothing moves under the mouse while buying.

const ICON_SIZE := Vector2(60, 60)
const BUTTON_WIDTH := 128.0

var session: TownSession
var place: PlaceDefinition
var index := 0

var _note: Label
var _buy: Button


func _init(new_session: TownSession, new_place: PlaceDefinition, new_index: int) -> void:
	session = new_session
	place = new_place
	index = new_index
	theme_type_variation = CandlelitStyles.SLIP_PANEL
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var goods := place.stock[index].goods
	var row := HBoxContainer.new()
	add_child(row)
	CandlelitStyles.add_picture(row, goods.icon, ICON_SIZE)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(words)
	CandlelitStyles.add_label(words, goods.display_name, CandlelitStyles.INK_LABEL)
	_note = CandlelitStyles.add_label(words, "", CandlelitStyles.INK_SOFT_LABEL)
	_buy = CandlelitStyles.add_button(
		row, "", PressGuard.wrap(_on_pressed), CandlelitStyles.INK_BUTTON
	)
	_buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_buy.custom_minimum_size.x = BUTTON_WIDTH


func refresh() -> void:
	var line := place.stock[index]
	var left := session.stock_left(place, index)
	_note.text = _note_for(line, left)
	var count := Shopping.possible(session, place, index, Settings.interface.buy_count)
	_buy.disabled = count < 1
	if left > 0 and not session.run.bag.has_room_for(line.goods):
		_buy.text = "Bag full"
	elif line.price < 1:
		_buy.text = "Take one" if count < 2 else "Take %d" % count
	elif count > 1:
		_buy.text = "%d for %d gold" % [count, count * line.price]
	else:
		_buy.text = "%d gold" % line.price


func _note_for(line: StockLine, left: int) -> String:
	var out := "%d left" % left if left > 0 else "Sold out today"
	if line.goods.slots > 1:
		out += ", takes %d slots" % line.goods.slots
	var have := session.run.bag.count_of(line.goods)
	if have > 0:
		out += ", you have %d" % have if line.goods.slots < 2 else ""
	return out


func _on_pressed() -> void:
	Shopping.buy(session, place, index, Settings.interface.buy_count)
