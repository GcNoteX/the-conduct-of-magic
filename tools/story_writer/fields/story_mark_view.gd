@tool
class_name StoryMarkView
extends StoryFieldView

## What something waits for: nothing, or a mark some quest leaves

var _button: Button


func refresh() -> void:
	var mark: StringName = value()
	_button.text = field.help if mark == &"" else "Once “%s” is done" % StoryMarks.words_of(mark)


func take_focus() -> void:
	_open()


## Opens a list of every mark, with who sets each one
static func open_list(new_desk: StoryDesk, title: String, none: String, action: Callable) -> void:
	var picker := StoryPicker.new(new_desk, title)
	picker.new_label = "Pick one, or write something new that gets done."
	if not none.is_empty():
		picker.add_option(none, &"", null)
	for mark in StoryMarks.all(new_desk.world()):
		var names: PackedStringArray = []
		for quest in StoryMarks.setters(new_desk.world(), mark):
			names.append(StoryWorld.title_of(quest))
		var note := ", ".join(names) if not names.is_empty() else "No quest does this yet"
		picker.add_option(StoryMarks.words_of(mark), mark, null, note)
	picker.picked.connect(action)
	picker.wrote_new.connect(
		func(words: String) -> void:
			var id := StoryMarks.id_from(words)
			if id != &"":
				action.call(id)
	)
	new_desk.wants_sheet.emit(picker)


func _build() -> void:
	_button = StoryLook.button(self, "", _open, StoryLook.CHIP_BUTTON)
	_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func _open() -> void:
	open_list(desk, field.label, field.help, func(mark: StringName) -> void: write(mark))
