@tool
class_name StoryTextView
extends StoryFieldView

## A big field for words that grows with them

const LONG_LINES := 2
const LONG_FIELDS: Array[StringName] = [&"words"]

var _text: StoryTextEdit


func refresh() -> void:
	var words: String = value()
	if _text.text != words:
		_text.show_words(words)


func take_focus() -> void:
	_text.grab_focus()
	_text.set_caret_line(_text.get_line_count() - 1)
	_text.set_caret_column(_text.get_line(_text.get_line_count() - 1).length())


func _build() -> void:
	_text = StoryTextEdit.new()
	_text.document = desk.document
	_text.placeholder_text = field.help
	_text.tooltip_text = ""
	if field.property in LONG_FIELDS:
		_text.custom_minimum_size.y = _text.height_of_lines(LONG_LINES)
	_text.written.connect(write)
	add_child(_text)
