@tool
class_name StorySwitchView
extends StoryFieldView

## Things that are on or off: a yes or no, the times of day somebody comes, or the stalls they
## come to

const PART_NAMES: Dictionary[VisitorNeed.Part, String] = {
	VisitorNeed.Part.MORNING: "Morning",
	VisitorNeed.Part.AFTERNOON: "Afternoon",
	VisitorNeed.Part.EVENING: "Evening",
}

## What each button switches
var _buttons: Dictionary[Button, Variant] = {}


func refresh() -> void:
	for button in _buttons:
		button.set_pressed_no_signal(_is_on(_buttons[button]))
		button.text = ("✓ " if button.button_pressed else "") + String(button.get_meta(&"name"))
		if field.kind == StoryField.Kind.SWITCH and not button.button_pressed:
			button.text = "No"


func _build() -> void:
	var row := HFlowContainer.new()
	add_child(row)
	match field.kind:
		StoryField.Kind.PARTS:
			for part in PART_NAMES:
				_add_switch(row, PART_NAMES[part], part)
		StoryField.Kind.STALLS:
			for stall in desk.world().town.stalls:
				_add_switch(row, stall.display_name, stall)
		_:
			_add_switch(row, "Yes", true)


func _add_switch(row: Node, text: String, what: Variant) -> void:
	var button := StoryLook.button(row, text, Callable(), StoryLook.CHIP_BUTTON)
	button.toggle_mode = true
	button.set_meta(&"name", text)
	button.toggled.connect(_on_toggled.bind(what))
	_buttons[button] = what


func _is_on(what: Variant) -> bool:
	if field.kind == StoryField.Kind.PARTS:
		return int(value()) & int(what) > 0
	if what is StallSpot:
		return thing in what.visitors
	return value() == true


func _on_toggled(is_on: bool, what: Variant) -> void:
	if field.kind == StoryField.Kind.PARTS:
		write(int(value()) | int(what) if is_on else int(value()) & ~int(what))
	elif what is StallSpot:
		desk.maker.set_at_stall(thing as VisitorNeed, what, is_on)
	else:
		write(is_on)
	refresh()
