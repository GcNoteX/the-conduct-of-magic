@tool
class_name StoryLineView
extends StoryFieldView

## One line of words. Ids only change once the writer is done with them.

var _line: LineEdit


func refresh() -> void:
	var words := String(value())
	if _line.text != words:
		var column := _line.caret_column
		_line.text = words
		_line.caret_column = column


func take_focus() -> void:
	_line.grab_focus()
	_line.caret_column = _line.text.length()


func _build() -> void:
	_line = add_line(self, desk.document)
	_line.placeholder_text = field.help
	_line.tooltip_text = field.help if field.kind == StoryField.Kind.ID else ""
	if field.kind == StoryField.Kind.ID:
		_line.text_submitted.connect(func(_words: String) -> void: _write_id())
		_line.focus_exited.connect(_write_id)
	else:
		_line.text_changed.connect(_on_typed)
		_line.focus_exited.connect(refresh)


## A one-line field that undoes together with the rest of the tool, or only its own words if
## there's no `document` because they aren't part of the story yet
static func add_line(parent: Node, document: StoryDocument) -> LineEdit:
	var out := LineEdit.new()
	out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	out.gui_input.connect(
		func(event: InputEvent) -> void:
			if document != null and StoryTyping.undo_or_redo(event, document):
				out.accept_event()
	)
	parent.add_child(out)
	return out


func _on_typed(words: String) -> void:
	var tidy := StoryTyping.curl_quotes(words)
	if tidy != words:
		var column := _line.caret_column
		_line.text = tidy
		_line.caret_column = column
	if not (field.is_needed and tidy.strip_edges().is_empty()):
		write(tidy)


func _write_id() -> void:
	var id := StoryMarks.id_from(_line.text)
	if id != &"" and id != StringName(value()):
		write(id)
	refresh()
