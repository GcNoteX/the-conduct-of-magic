@tool
class_name SettingFields
extends VBoxContainer

## Boxes and buttons for every setting of one part of the rules, such as a growth pattern. They
## are made from the part's own script, so a new kind of pattern gets them by itself.

## A setting was changed
signal set_to(field: StringName, value: Variant)
## Text is being typed, and the box shows it already
signal typed(field: StringName, text: String)

const MOST := 20

var _types: Array[NodeType]


func _init(types: Array[NodeType]) -> void:
	_types = types


func show_part(part: Resource, skipped: Array[StringName] = []) -> void:
	CandlelitStyles.clear(self)
	for property in part.get_property_list():
		var usage: int = property.usage
		if not (usage & PROPERTY_USAGE_SCRIPT_VARIABLE and usage & PROPERTY_USAGE_EDITOR):
			continue
		if StringName(property.name) not in skipped:
			_add_field(property, part.get(property.name))


func _add_field(property: Dictionary, value: Variant) -> void:
	var field := StringName(property.name)
	var row := WorkshopStyle.add_row(self, 12)
	var label := WorkshopStyle.add_small(row, PlainWords.of_field(field))
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.custom_minimum_size.x = WorkshopStyle.px(190)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	match property.type:
		TYPE_OBJECT when &"NodeType" in [property.class_name, StringName(property.hint_string)]:
			_add_nodes(row, field, value)
		TYPE_INT, TYPE_FLOAT:
			_add_number(row, property, value)
		TYPE_BOOL:
			var box := WorkshopStyle.add_switch(
				row, "Yes" if value else "No", func(on: bool) -> void: set_to.emit(field, on)
			)
			box.set_pressed_no_signal(value)
		TYPE_STRING, TYPE_STRING_NAME:
			var line := LineEdit.new()
			line.text = value
			line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.text_changed.connect(func(text: String) -> void: typed.emit(field, text))
			row.add_child(line)
		_:
			WorkshopStyle.add_small(row, "Set this one in the inspector.")


func _add_nodes(row: HBoxContainer, field: StringName, value: NodeType) -> void:
	for type in _types:
		var button := NodeButton.new(type, false)
		button.button_pressed = type == value
		button.pressed.connect(func() -> void: set_to.emit(field, type))
		row.add_child(button)


func _add_number(row: HBoxContainer, property: Dictionary, value: Variant) -> void:
	var box := SpinBox.new()
	box.min_value = 0
	box.max_value = MOST
	box.step = 1.0 if property.type == TYPE_INT else 0.05
	if property.hint == PROPERTY_HINT_RANGE:
		var limits: PackedStringArray = (property.hint_string as String).split(",")
		box.min_value = limits[0].to_float()
		box.max_value = limits[1].to_float()
	box.set_value_no_signal(value)
	box.custom_minimum_size.x = WorkshopStyle.px(110)
	box.value_changed.connect(
		func(number: float) -> void:
			set_to.emit(StringName(property.name), type_convert(number, property.type))
	)
	row.add_child(box)
