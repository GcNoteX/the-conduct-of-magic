@tool
class_name StoryChoiceView
extends StoryFieldView

## One out of a few, all in sight: what kind of item goods are, what they're made of, or which
## reagent they are

## What each button picks
var _buttons: Dictionary[Button, Variant] = {}


func refresh() -> void:
	for button in _buttons:
		button.set_pressed_no_signal(_buttons[button] == value())
		button.text = ("✓ " if button.button_pressed else "") + String(button.get_meta(&"name"))


func _build() -> void:
	var row := HFlowContainer.new()
	add_child(row)
	match field.property:
		&"kind":
			for kind in GoodsDefinition.KIND_NAMES:
				_add_choice(row, name_of_kind(kind), kind)
		&"essence":
			_add_choice(row, "Nothing", null)
			for essence in desk.world().essences:
				_add_choice(row, essence.display_name, essence)
		&"reagent":
			_add_choice(row, "No", null)
			for reagent in desk.world().reagents:
				_add_choice(row, "As %s" % reagent.display_name.to_lower(), reagent)


static func name_of_kind(kind: GoodsDefinition.Kind) -> String:
	if kind == GoodsDefinition.Kind.NONE:
		return "Something else"
	var words := GoodsDefinition.KIND_NAMES[kind].get_slice(" ", 1)
	return words[0].to_upper() + words.substr(1)


func _add_choice(row: Node, text: String, what: Variant) -> void:
	var button := StoryLook.button(row, text, _pick.bind(what), StoryLook.CHIP_BUTTON)
	button.toggle_mode = true
	button.set_meta(&"name", text)
	_buttons[button] = what


func _pick(what: Variant) -> void:
	write(what)
	refresh()
