@tool
class_name StoryMarksView
extends StoryFieldView

## What an answer leaves done for good, and under each mark everything in the world that waits
## for it. Each of those can be clicked.

const MOST_EFFECTS := 5

var _list: VBoxContainer
var _shown := ""


func refresh() -> void:
	# Rebuilt only when it says something else, because anything in the world can wait for a mark
	var marks: Array[StringName] = value()
	var now: PackedStringArray = []
	for mark in marks:
		now.append(mark)
		for effect in StoryMarks.effects(desk.world(), mark):
			now.append(effect.describe())
	var text := "\n".join(now)
	if text == _shown and _list.get_child_count() > 0:
		return
	_shown = text
	CandlelitStyles.clear(_list)
	for mark in marks:
		_add_mark(mark)
	var row := HFlowContainer.new()
	_list.add_child(row)
	if marks.is_empty():
		StoryLook.label(row, field.help)
	StoryLook.button(row, "Add…", _open, StoryLook.CHIP_BUTTON)


func take_focus() -> void:
	_open()


func _build() -> void:
	_list = StoryLook.box(self, 6) as VBoxContainer


func _add_mark(mark: StringName) -> void:
	var slip := StoryLook.panel(_list, CandlelitStyles.SLIP_PANEL)
	var box := StoryLook.box(slip, 2)
	var top := StoryLook.box(box, 6, true)
	StoryLook.short_label(top, StoryMarks.words_of(mark), CandlelitStyles.INK_LABEL)
	StoryLook.button(top, "Rename", _open_rename.bind(mark))
	StoryLook.button(top, "Take away", _take_away.bind(mark))
	var effects := StoryMarks.effects(desk.world(), mark)
	for effect in effects.slice(0, MOST_EFFECTS):
		var line := StoryLook.button(box, "→ " + effect.describe(), _go_to.bind(effect.thing))
		line.alignment = HORIZONTAL_ALIGNMENT_LEFT
		line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		line.custom_minimum_size.x = 60.0
	if effects.size() > MOST_EFFECTS:
		StoryLook.label(box, "…and %d more" % (effects.size() - MOST_EFFECTS))
	var row := HFlowContainer.new()
	box.add_child(row)
	StoryLook.button(row, "Add a picture to the map…", _add_picture.bind(mark))


func _open() -> void:
	StoryMarkView.open_list(desk, "What is done for good", "", _add)


func _add(mark: StringName) -> void:
	var marks: Array[StringName] = value()
	if mark not in marks:
		desk.document.insert(thing, field.property, mark, -1, "Done for good")


func _take_away(mark: StringName) -> void:
	desk.document.remove(thing, field.property, mark, "Take away")


func _open_rename(mark: StringName) -> void:
	StoryAsk.open(
		desk,
		"Rename “%s” everywhere" % StoryMarks.words_of(mark),
		"Everything that waits for it goes along. Saved games from before won’t know it.",
		StoryMarks.words_of(mark),
		func(words: String) -> void:
			var id := StoryMarks.id_from(words)
			if id != &"" and id != mark:
				StoryMarks.rename(desk.document, mark, id)
	)


func _go_to(target: Resource) -> void:
	desk.go_to(target)


func _add_picture(mark: StringName) -> void:
	StoryPatchMaker.open(desk, mark)
