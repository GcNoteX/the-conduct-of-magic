@tool
class_name StoryNumberView
extends StoryFieldView

## A whole or broken number, typed or stepped with two buttons

const STEP := 5

var _line: LineEdit


func refresh() -> void:
	if not _line.has_focus() or float(_line.text) != float(value()):
		_line.text = str(value())


func take_focus() -> void:
	_line.grab_focus()
	_line.select_all()


func _build() -> void:
	var row := StoryLook.box(self, 4, true)
	StoryLook.button(row, "−", _step.bind(-STEP), StoryLook.CHIP_BUTTON)
	_line = StoryLineView.add_line(row, desk.document)
	_line.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_line.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_line.custom_minimum_size.x = 76.0
	_line.text_changed.connect(_on_typed)
	_line.focus_exited.connect(refresh)
	StoryLook.button(row, "+", _step.bind(STEP), StoryLook.CHIP_BUTTON)


func _on_typed(words: String) -> void:
	if words.is_valid_float():
		_write_number(float(words))


func _step(by: int) -> void:
	_write_number(float(value()) + by)
	_line.text = str(value())


func _write_number(number: float) -> void:
	write(maxi(int(number), 0) if value() is int else number)
