@tool
class_name WorkshopSheet
extends Control

## A question over the whole workshop: what it is about, what to know first, and the answers

var _title: Label
var _lines: VBoxContainer
var _answers: HBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var card := WorkshopStyle.add_card(centre)
	card.add_theme_constant_override("separation", int(WorkshopStyle.px(14)))
	(card.get_parent() as Control).custom_minimum_size = WorkshopStyle.size(880, 0)
	_title = CandlelitStyles.add_text(card, "", CandlelitStyles.HEADING_LABEL)
	_lines = WorkshopStyle.add_scroll(card, 6)
	_answers = WorkshopStyle.add_row(card, 12)
	hide()


## Each line is {text, colour}. Each answer is {text, action, style}; every one closes the sheet.
func ask(title: String, lines: Array[Dictionary], answers: Array[Dictionary]) -> void:
	_title.text = title
	CandlelitStyles.clear(_lines)
	for line in lines:
		WorkshopStyle.add_small(_lines, line.text, line.get("colour", CandlelitStyles.CREAM))
	var scroll := _lines.get_parent().get_parent() as Control
	scroll.custom_minimum_size.y = WorkshopStyle.px(minf(560, 44 * lines.size()))
	CandlelitStyles.clear(_answers)
	for answer in answers:
		var button := CandlelitStyles.add_button(
			_answers, answer.text, _answer.bind(answer.action), answer.get("style", &"")
		)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	show()


func _answer(action: Callable) -> void:
	hide()
	if action.is_valid():
		action.call()
