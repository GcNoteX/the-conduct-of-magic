@tool
class_name StoryTextEdit
extends TextEdit

## A text field for writing in: it grows with the words, turns straight quotes into curly ones,
## undoes together with the rest of the tool, and lets the page scroll when the wheel turns

signal written(words: String)

const WHEEL_STEP := 90

var document: StoryDocument


func _init() -> void:
	wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	scroll_fit_content_height = true
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	context_menu_enabled = true
	text_changed.connect(_on_text_changed)


func show_words(words: String) -> void:
	var line := get_caret_line()
	var column := get_caret_column()
	text = words
	clear_undo_history()
	set_caret_line(mini(line, get_line_count() - 1))
	set_caret_column(column)


func height_of_lines(count: int) -> float:
	return 30.0 * count + 20.0


func _gui_input(event: InputEvent) -> void:
	if StoryTyping.undo_or_redo(event, document):
		accept_event()
		return
	var key := event as InputEventKey
	if key != null and key.pressed and key.keycode == KEY_TAB:
		# Tab goes to the next field instead of into the words
		var next := find_prev_valid_focus() if key.shift_pressed else find_next_valid_focus()
		if next != null:
			next.grab_focus()
		accept_event()
	var button := event as InputEventMouseButton
	if button != null and button.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_scroll_page(button)
		accept_event()


func _scroll_page(button: InputEventMouseButton) -> void:
	var parent := get_parent()
	while parent != null and not parent is ScrollContainer:
		parent = parent.get_parent()
	if parent != null and button.pressed:
		var way := 1 if button.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
		(parent as ScrollContainer).scroll_vertical += roundi(way * WHEEL_STEP * button.factor)


func _on_text_changed() -> void:
	var tidy := StoryTyping.curl_quotes(text)
	if tidy != text:
		show_words(tidy)
	written.emit(text)
