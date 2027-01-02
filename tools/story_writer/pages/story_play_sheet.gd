@tool
class_name StoryPlaySheet
extends VBoxContainer

## A quest's conversation in the real panel, as the player sees it. Every answer can be taken,
## gone back on and tried the other way.

const SHOWN_AT_MOST := 1.0
const SIDE_WIDTH := 270.0
## What the panel is filled with before anything can be played
const SAY_FIRST := "Before it can be played:\n%s"

var _desk: StoryDesk
var _quest: QuestDefinition
var _trial: StoryTrial
var _panel: QuestPanel
var _holder: Control
var _notes: VBoxContainer
## Whether the player has whatever is asked for
var _has_things := true
## The answers taken so far, as the place of each in its step
var _answers: PackedInt32Array = []
var _is_waiting := false


func _init(desk: StoryDesk, quest: QuestDefinition) -> void:
	_desk = desk
	_quest = quest


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	var top := StoryLook.box(self, 8, true)
	StoryLook.label(top, "As the player sees it", CandlelitStyles.INK_HEADING_LABEL)
	StoryLook.gap(top)
	var has := StoryLook.button(top, "", Callable(), StoryLook.CHIP_BUTTON)
	has.toggle_mode = true
	has.button_pressed = true
	has.text = "✓ Has what’s asked for"
	has.toggled.connect(
		func(is_on: bool) -> void:
			_has_things = is_on
			has.text = ("✓ " if is_on else "") + "Has what’s asked for"
			_replay(_answers.duplicate())
	)
	StoryLook.button(top, "Back one answer", _go_back, CandlelitStyles.INK_BUTTON)
	StoryLook.button(
		top, "Start over", _replay.bind(PackedInt32Array()), CandlelitStyles.INK_BUTTON
	)
	StoryLook.button(top, "Close", _desk.close_sheet, CandlelitStyles.LEAVE_BUTTON)
	var row := StoryLook.box(self, 14, true)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var ground := PanelContainer.new()
	ground.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ground.add_theme_stylebox_override(&"panel", StoryLook.flat(CandlelitStyles.DUSK, 8))
	row.add_child(ground)
	_holder = Control.new()
	_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_holder.clip_contents = true
	_holder.theme = StoryLook.game_theme()
	_holder.resized.connect(_fit)
	ground.add_child(_holder)
	var side := StoryLook.scroll(row)
	side.size_flags_horizontal = Control.SIZE_SHRINK_END
	side.custom_minimum_size.x = SIDE_WIDTH
	_notes = StoryLook.box(side, 8) as VBoxContainer
	_notes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_replay([])


## What is missing for the panel to open at all
static func missing_for(quest: QuestDefinition) -> PackedStringArray:
	var out: PackedStringArray = []
	if quest.person == null:
		out.append("Pick who it’s about.")
	if quest.steps.is_empty():
		out.append("Add a step.")
	for i in quest.steps.size():
		for choice in quest.steps[i].choices:
			if choice.label.is_empty():
				out.append("Write on every button in step %d." % (i + 1))
				break
	return out


## Starts again and takes some answers at once
func _replay(answers: PackedInt32Array) -> void:
	_answers.clear()
	CandlelitStyles.clear(_holder)
	_panel = null
	var missing := missing_for(_quest)
	if not missing.is_empty():
		var words := CandlelitStyles.add_text(_holder, SAY_FIRST % "\n".join(missing))
		words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		return
	_trial = StoryTrial.new(_desk.world(), _quest, false)
	_panel = QuestPanel.new()
	_holder.add_child(_panel)
	_panel.resized.connect(_fit)
	_panel.closed.connect(_desk.close_sheet)
	_get_ready()
	_panel.open(_trial.session, _quest)
	_trial.session.quests.moved_on.connect(_on_moved_on)
	for answer in answers:
		var step := _trial.session.quests.step_of(_quest)
		if step != null and answer < step.choices.size():
			_force(step.choices[answer])
	_panel.open(_trial.session, _quest)
	_trial.session.quests.changed.connect(_refresh)
	_show_notes()
	_fit.call_deferred()


## Takes an answer whether or not the player has what it asks for
func _force(choice: QuestChoice) -> void:
	_trial.get_ready_for(_trial.session.quests.step_of(_quest))
	_trial.session.quests.choose(_quest, choice)


func _get_ready() -> void:
	var step := _trial.session.quests.step_of(_quest)
	if _has_things and step != null:
		_trial.get_ready_for(step)
	else:
		_trial.session.run.bag.contents.clear()


func _go_back() -> void:
	if not _answers.is_empty():
		_replay(_answers.slice(0, _answers.size() - 1))


func _on_moved_on(quest: QuestDefinition, choice: QuestChoice) -> void:
	_answers.append(quest.steps[_answers.size()].choices.find(choice))
	_get_ready()


## As in the town: the panel is filled again once everything has changed
func _refresh() -> void:
	if not _is_waiting:
		_is_waiting = true
		_refresh_now.call_deferred()


func _refresh_now() -> void:
	_is_waiting = false
	if _panel != null and is_inside_tree():
		_panel.refresh()
		_show_notes()


func _show_notes() -> void:
	CandlelitStyles.clear(_notes)
	StoryLook.label(_notes, "So far", CandlelitStyles.INK_HEADING_LABEL)
	if _answers.is_empty():
		CandlelitStyles.add_text(_notes, "Nothing answered yet.", StoryLook.SMALL_INK_LABEL)
	for i in _answers.size():
		var choice := _quest.steps[i].choices[_answers[i]]
		CandlelitStyles.add_text(
			_notes, "%d. %s" % [i + 1, choice.label], CandlelitStyles.INK_LABEL
		)
		for line in _changes_of(choice):
			CandlelitStyles.add_text(_notes, line, StoryLook.SMALL_INK_LABEL)
	if _trial.session.quests.is_done(_quest):
		StoryLook.label(_notes, "The end", CandlelitStyles.INK_HEADING_LABEL)


func _changes_of(choice: QuestChoice) -> PackedStringArray:
	var out: PackedStringArray = []
	if choice.pay > 0:
		out.append("+%d gold" % choice.pay)
	if choice.teaches != null:
		out.append("Learns %s" % choice.teaches.display_name)
	for mark in choice.marks:
		out.append("Done for good: %s" % StoryMarks.words_of(mark))
		for effect in StoryMarks.effects(_desk.world(), mark):
			out.append("→ " + effect.describe())
	return out


## Shows the whole panel, smaller if there isn't room for it
func _fit() -> void:
	if _panel == null or _panel.size.x < 1.0:
		return
	_panel.reset_size()
	var room := _holder.size / _panel.size
	var fit := minf(minf(room.x, room.y), SHOWN_AT_MOST)
	_panel.scale = Vector2.ONE * fit
	_panel.position = ((_holder.size - _panel.size * fit) / 2.0).max(Vector2.ZERO)
