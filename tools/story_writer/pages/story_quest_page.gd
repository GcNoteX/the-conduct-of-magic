@tool
class_name StoryQuestPage
extends StoryPage

## All the quests in a list, and the open one written out as a flow: who it's about, then each
## step with the answers side by side and what every answer changes in the world

signal wants_play(quest: QuestDefinition)
signal wants_try(thing: Resource)

const NEW_QUEST := (
	"What is it called? You can change that later. It starts as a draft, so it isn’t in the"
	+ " game yet."
)
const ARROW := "↓"
## An answer on its own is laid out in two columns, split after this field
const LAST_ON_THE_LEFT := &"thanks"
## An answer needs at least this much room, or it goes under the others
const ANSWER_WIDTH := 375.0

var _title: LineEdit
var _draft: Button


func _sign() -> Array:
	var quest := shown as QuestDefinition
	if quest == null or quest not in desk.world().town.quests:
		var quests := desk.world().town.quests
		shown = quests[0] if not quests.is_empty() else null
		quest = shown as QuestDefinition
	var out: Array = [quest]
	if quest != null:
		for step in quest.steps:
			out.append(step)
			out.append_array(step.choices)
	out.append_array([_is_wide(), _answers_in_a_row()])
	return out


func _build() -> void:
	_build_list("New quest", ask_for_new)
	_build_sheet()


## Asks for a name and starts a quest in the middle of town
func ask_for_new() -> void:
	StoryAsk.open(
		desk,
		"A new quest",
		NEW_QUEST,
		"",
		func(title: String) -> void:
			var at := desk.world().town.start + Vector2(0, 60)
			desk.go_to(desk.maker.add_quest(title, at))
	)


func sync() -> void:
	super()
	var quest := shown as QuestDefinition
	if quest == null:
		return
	if _title.text != quest.title:
		var column := _title.caret_column
		_title.text = quest.title
		_title.caret_column = column
	_draft.set_pressed_no_signal(quest.is_draft)
	_draft.text = "✓ Draft" if quest.is_draft else "Draft"


func _refresh_list() -> void:
	CandlelitStyles.clear(_list)
	for quest in desk.world().town.quests:
		var steps := "%d step%s" % [quest.steps.size(), "" if quest.steps.size() == 1 else "s"]
		var note := "Draft, %s" % steps if quest.is_draft else steps
		if quest in desk.document.dirty_files():
			note += ", not saved"
		_add_row(quest, quest.person, StoryWorld.title_of(quest), note, open.bind(quest))


func _rebuild() -> void:
	CandlelitStyles.clear(_sheet)
	var quest := shown as QuestDefinition
	if quest == null:
		CandlelitStyles.add_text(
			_sheet, "There are no quests yet. Start one on the left.", CandlelitStyles.INK_LABEL
		)
		return
	_add_header(quest)
	for i in quest.steps.size():
		_add_step(quest, i)
	var last := StoryLook.box(_sheet, 10, true)
	last.alignment = BoxContainer.ALIGNMENT_CENTER
	StoryLook.button(last, "Add a step", _add_new_step.bind(quest), CandlelitStyles.INK_BUTTON)


func _add_header(quest: QuestDefinition) -> void:
	var top := StoryLook.box(_sheet, 8, true)
	_title = StoryLineView.add_line(top, desk.document)
	_title.add_theme_font_size_override(
		"font_size", get_theme_font_size("font_size", CandlelitStyles.INK_HEADING_LABEL)
	)
	_title.placeholder_text = "What is it called?"
	_title.text = quest.title
	_title.text_changed.connect(_on_title_typed)
	_draft = StoryLook.button(top, "Draft", Callable(), StoryLook.CHIP_BUTTON)
	_draft.toggle_mode = true
	_draft.tooltip_text = "A draft isn’t in the game yet. “Try it” works all the same."
	_draft.toggled.connect(
		func(is_on: bool) -> void: desk.document.set_value(quest, &"is_draft", is_on, "Draft")
	)
	if not _is_wide():
		top = StoryLook.box(_sheet, 8, true)
	StoryLook.button(top, "Play it here", wants_play.emit.bind(quest), CandlelitStyles.INK_BUTTON)
	StoryLook.button(
		top, "Try it in the game", wants_try.emit.bind(quest), CandlelitStyles.GOLD_BUTTON
	)
	_add_tools(top, desk.document.world.town, &"quests", quest, "quest")
	_add_about(quest)


## Who it's about on the left, and the rumour next to it
func _add_about(quest: QuestDefinition) -> void:
	var row := StoryLook.box(_sheet, 18, true)
	var left := StoryLook.box(row, 8)
	left.custom_minimum_size.x = 290.0
	var right := StoryLook.box(row, 8)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var folded := StoryLook.box(right, 8)
	for field in StoryFields.of(quest):
		match field.kind:
			StoryField.Kind.PERSON, StoryField.Kind.PLACE:
				StoryFieldView.add(left, desk, quest, field)
			StoryField.Kind.TEXT, StoryField.Kind.MARK:
				StoryFieldView.add(folded, desk, quest, field)
	StoryForm.add_fold(right, desk, quest)


func _add_step(quest: QuestDefinition, index: int) -> void:
	var step := quest.steps[index]
	if index > 0:
		var arrow := StoryLook.label(_sheet, ARROW, CandlelitStyles.INK_HEADING_LABEL)
		arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var card := StoryLook.box(StoryLook.panel(_sheet, StoryLook.CARD_PANEL), 10)
	var top := StoryLook.box(card, 4, true)
	StoryLook.label(top, "Step %d" % (index + 1), StoryLook.STEP_LABEL)
	StoryLook.gap(top)
	_add_tools(top, quest, &"steps", step, "step")
	StoryForm.fill(card, desk, step)
	var is_choice := step.choices.size() > 1
	var head := StoryLook.box(card, 8, true)
	StoryLook.label(head, "The player picks one" if is_choice else "The player answers")
	StoryLook.gap(head)
	StoryLook.button(head, "Add another answer", _add_new_choice.bind(quest, step))
	var answers := GridContainer.new()
	answers.columns = clampi(_answers_in_a_row(), 1, maxi(step.choices.size(), 1))
	answers.add_theme_constant_override(&"h_separation", 12)
	answers.add_theme_constant_override(&"v_separation", 12)
	card.add_child(answers)
	for choice in step.choices:
		_add_choice(answers, step, choice)


func _answers_in_a_row() -> int:
	return maxi(
		floori(minf(_scroll.size.x, WIDEST_PAGE) / (ANSWER_WIDTH * StoryLook.scale_of(self))), 1
	)


func _add_choice(row: Node, step: QuestStep, choice: QuestChoice) -> void:
	var slip := StoryLook.panel(row, StoryLook.PAGE_PANEL)
	slip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slip.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var box := StoryLook.box(slip, 10)
	var top := StoryLook.box(box, 2, true)
	StoryLook.label(top, "Answer %d" % (step.choices.find(choice) + 1))
	StoryLook.gap(top)
	_add_tools(top, step, &"choices", choice, "answer")
	if step.choices.size() == 1 and _is_wide():
		StoryForm.fill_columns(box, desk, choice, LAST_ON_THE_LEFT)
	else:
		StoryForm.fill(box, desk, choice)


## Small buttons to move, copy and delete something in a list
func _add_tools(
	row: Node, owner: Resource, property: StringName, item: Resource, name: String
) -> void:
	var list: Array = owner.get(property)
	var at := list.find(item)
	var is_row := property == &"choices"
	for way: Array in [["←" if is_row else "↑", -1], ["→" if is_row else "↓", 1]]:
		var by: int = way[1]
		var arrow := StoryLook.button(
			row, way[0], desk.document.move.bind(owner, property, item, by)
		)
		arrow.tooltip_text = "Move this %s" % name
		if property != &"quests":
			arrow.disabled = at + by < 0 or at + by >= list.size()
	StoryLook.button(row, "Copy", _copy.bind(owner, item))
	StoryLook.button(row, "Delete", _delete.bind(owner, property, item, name))


## Adds something with the cursor already in it
func _add_new_step(quest: QuestDefinition) -> void:
	desk.go_to(quest, desk.maker.add_step(quest), &"words")


func _add_new_choice(quest: QuestDefinition, step: QuestStep) -> void:
	desk.go_to(quest, desk.maker.add_choice(step), &"label")


func _copy(owner: Resource, item: Resource) -> void:
	if item is QuestDefinition:
		desk.go_to(desk.maker.copy_quest(item))
	elif item is QuestStep:
		desk.go_to(owner, desk.maker.copy_step(owner, item), &"words")
	else:
		desk.go_to(shown, desk.maker.copy_choice(owner, item), &"label")


func _delete(owner: Resource, property: StringName, item: Resource, name: String) -> void:
	desk.document.remove(owner, property, item, "Delete %s" % name)
	desk.told.emit("The %s is gone. Undo brings it back." % name)


func _on_title_typed(words: String) -> void:
	var tidy := StoryTyping.curl_quotes(words)
	desk.document.set_value(shown, &"title", tidy, "Name")
