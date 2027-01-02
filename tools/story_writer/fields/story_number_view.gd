@tool
class_name StoryNumberView
extends StoryFieldView

## A whole or broken number, typed, stepped with two buttons, or one at a time with the arrow keys

const WIDTH := 76.0
const BARE_WIDTH := 58.0

var _line: LineEdit


func refresh() -> void:
	if not _line.has_focus() or float(_line.text) != float(value()):
		_line.text = str(value())


func take_focus() -> void:
	_line.grab_focus()
	_line.select_all()


func _build() -> void:
	var row := StoryLook.box(self, 4, true)
	if not field.is_bare:
		StoryLook.button(row, "−", _step.bind(-field.step), StoryLook.CHIP_BUTTON)
	_line = StoryLineView.add_line(row, desk.document)
	_line.select_all_on_focus = true
	_line.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_line.custom_minimum_size.x = WIDTH
	if field.is_bare:
		_line.custom_minimum_size.x = BARE_WIDTH * StoryLook.scale_of(self)
	_line.add_theme_constant_override(&"minimum_character_width", 0)
	_line.gui_input.connect(_on_key)
	_line.text_changed.connect(_on_typed)
	_line.focus_exited.connect(refresh)
	if not field.is_bare:
		StoryLook.button(row, "+", _step.bind(field.step), StoryLook.CHIP_BUTTON)


func _on_typed(words: String) -> void:
	if words.is_valid_float():
		_write_number(float(words))


func _on_key(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_up", true):
		_step(1)
	elif event.is_action_pressed(&"ui_down", true):
		_step(-1)
	else:
		return
	_line.accept_event()


func _step(by: int) -> void:
	_write_number(float(value()) + by)
	_line.text = str(value())


func _write_number(number: float) -> void:
	var inside := clampf(number, field.least, field.most)
	write(int(inside) if value() is int else inside)
