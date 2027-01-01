@tool
class_name StoryOfferRow
extends StoryFieldView

## One thing a place sells or teaches: its picture and name, which can be changed for another, the
## numbers, and small buttons to move it or take it away. Whatever is wrong with it is said below.

const GAP := 6
const ICON := Vector2(40, 40)
const TOOLS_WIDTH := 84.0
const TOOL_WIDTH := 28.0

var _picture: Control
var _name: Button
var _worth: Button
## The picture that is drawn now
var _shown: Resource


func refresh() -> void:
	var now: Resource = value()
	if now == null:
		_name.text = "Pick something"
		_worth.hide()
		return
	_name.text = String(now.get(&"display_name"))
	_name.tooltip_text = _name.text
	if now is GoodsDefinition:
		_worth.text = "worth %d" % now.worth if now.worth > 0 else "about it"
		_worth.tooltip_text = "Open %s" % _name.text.to_lower()
	# The icon may have been changed under Goods
	var picture: Resource = now.icon if now is GoodsDefinition else now
	if picture != _shown:
		_shown = picture
		StoryPicker.show_picture(_picture, picture)


func take_focus() -> void:
	_open()


func show_problems() -> void:
	var all: Array[StoryProblem] = []
	for property: StringName in [field.property, &"price", &"each_morning"]:
		all.append_array(desk.problems_of(thing, property))
	_show(all)


func _build() -> void:
	var row := StoryLook.box(self, GAP, true)
	_picture = Control.new()
	_picture.custom_minimum_size = ICON * StoryLook.scale_of(self)
	_picture.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_picture)
	var words := StoryLook.box(row, -6)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	_name = _add_link(words, _open)
	_name.add_theme_color_override(&"font_color", CandlelitStyles.INK)
	if thing is StockLine:
		_worth = _add_link(words, func() -> void: desk.go_to(value()))
	_add_number(row, &"price", "Price")
	if thing is StockLine:
		_add_number(row, &"each_morning", "How many each morning")
	_add_tools(row)


func _add_link(words: Node, action: Callable) -> Button:
	var out := StoryLook.button(words, "", action)
	out.alignment = HORIZONTAL_ALIGNMENT_LEFT
	out.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	out.custom_minimum_size.x = 40.0
	return out


func _add_number(row: Node, property: StringName, label: String) -> void:
	var number := StoryField.new(property, StoryField.Kind.NUMBER, label).bare()
	var view := StoryFieldView.add(row, desk, thing, number)
	view.size_flags_horizontal = Control.SIZE_SHRINK_END
	view.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	view.tooltip_text = label


func _add_tools(row: Node) -> void:
	var place := desk.world().place_of(thing)
	var property := &"stock" if thing is StockLine else &"lessons"
	var offers: Array = place.get(property)
	var at := offers.find(thing)
	var tools := StoryLook.box(row, 0, true)
	tools.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var scale_now := StoryLook.scale_of(self)
	tools.custom_minimum_size.x = TOOLS_WIDTH * scale_now
	for way: Array in [["↑", -1, "Move up"], ["↓", 1, "Move down"]]:
		var move := desk.document.move.bind(place, property, thing, way[1])
		var arrow := StoryLook.button(tools, way[0], move)
		arrow.tooltip_text = way[2]
		arrow.disabled = at + way[1] < 0 or at + way[1] >= offers.size()
	var take := StoryLook.button(
		tools, "×", desk.document.remove.bind(place, property, thing, "Take away")
	)
	take.tooltip_text = "Take it off the list"
	for button: Button in tools.get_children():
		button.custom_minimum_size.x = TOOL_WIDTH * scale_now


func _open() -> void:
	var is_goods := thing is StockLine
	var picker := StoryPicker.new(desk, "What instead?")
	var things: Array[Resource] = []
	things.assign(desk.world().goods if is_goods else desk.world().shapes)
	for other in things:
		picker.add_option(String(other.get(&"display_name")), other, other)
	picker.picked.connect(
		func(what: Resource) -> void:
			desk.document.set_value(thing, field.property, what, "What it is")
	)
	desk.wants_sheet.emit(picker)
