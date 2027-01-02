@tool
class_name QuestPanel
extends TownPanel

## Talking to somebody with a quest: hear what is going on, and answer it. Afterwards it says
## what changed and what the player learned.

const ICON_SIZE := Vector2(72, 72)

var quest: QuestDefinition
## The answer just given, while the panel shows what came of it
var _answered: QuestChoice


func open(new_session: TownSession, new_quest: QuestDefinition) -> void:
	session = new_session
	quest = new_quest
	_answered = null
	session.quests.meet(quest)
	show_person(quest.person)
	refresh()


func refresh() -> void:
	CandlelitStyles.clear(content)
	CandlelitStyles.add_label(content, quest.title, CandlelitStyles.INK_HEADING_LABEL)
	var step := session.quests.step_of(quest)
	if _answered != null:
		_show_outcome(step != null)
		return
	if step == null:
		var last: QuestChoice = session.quests.choices_made(quest).back()
		_add_speech(last.thanks)
	else:
		_add_speech(step.words)
		for choice in step.choices:
			_add_choice(choice)
	add_leave_button("Back to the map")


func _show_outcome(goes_on: bool) -> void:
	_add_speech(_answered.thanks)
	if not _answered.lore.is_empty():
		CandlelitStyles.add_text(content, _answered.lore, CandlelitStyles.INK_LABEL)
	if not _answered.news.is_empty() or _answered.pay > 0:
		var slip := PanelContainer.new()
		slip.theme_type_variation = CandlelitStyles.SLIP_PANEL
		content.add_child(slip)
		var words := VBoxContainer.new()
		slip.add_child(words)
		if not _answered.news.is_empty():
			CandlelitStyles.add_text(words, _answered.news, CandlelitStyles.INK_LABEL)
		if _answered.pay > 0:
			CandlelitStyles.add_label(
				words, "You were given %d gold." % _answered.pay, CandlelitStyles.INK_SOFT_LABEL
			)
	if goes_on:
		_add_gold_button(content, "Go on", PressGuard.wrap(_go_on), false)
	add_leave_button("Back to the map")


func _go_on() -> void:
	_answered = null
	refresh()


func _add_speech(words: String) -> void:
	CandlelitStyles.add_text(content, CandlelitStyles.spoken(words), CandlelitStyles.INK_LABEL)


func _add_choice(choice: QuestChoice) -> void:
	if choice.wanted == null:
		_add_gold_button(content, choice.label, PressGuard.wrap(_choose.bind(choice)), false)
		return
	var slip := PanelContainer.new()
	slip.theme_type_variation = CandlelitStyles.SLIP_PANEL
	content.add_child(slip)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	slip.add_child(row)
	var thing := session.quests.thing_for(choice)
	var goods := thing.goods if thing != null else choice.wanted.goods
	if goods != null:
		CandlelitStyles.add_picture(row, goods.icon, ICON_SIZE)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(words)
	CandlelitStyles.add_text(words, choice.wanted.describe(), CandlelitStyles.INK_LABEL)
	if thing == null:
		CandlelitStyles.add_text(words, _missing_text(choice), CandlelitStyles.INK_SOFT_LABEL)
	elif choice.wanted.goods == null:
		CandlelitStyles.add_text(
			words, "You’d give: %s" % thing.describe(), CandlelitStyles.INK_SOFT_LABEL
		)
	_add_gold_button(row, choice.label, PressGuard.wrap(_choose.bind(choice)), thing == null)


func _missing_text(choice: QuestChoice) -> String:
	var wish := choice.wanted.wish
	if wish != null:
		for shape in wish.wanted:
			if not session.knows(shape):
				return "You don’t know %s yet" % shape.display_name
	return "You don’t have this yet"


func _choose(choice: QuestChoice) -> void:
	_answered = choice
	session.quests.choose(quest, choice)


func _add_gold_button(parent: Node, text: String, action: Callable, disabled: bool) -> void:
	var button := CandlelitStyles.add_button(parent, text, action, CandlelitStyles.GOLD_BUTTON)
	button.custom_minimum_size = Vector2(200, 60)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.disabled = disabled
