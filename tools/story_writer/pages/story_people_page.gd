@tool
class_name StoryPeoplePage
extends StoryPage

## Everybody in town, with their pictures, and where the open one is used

var _uses: VBoxContainer


func _sign() -> Array:
	var people := desk.world().people
	if shown == null or shown not in people:
		shown = people[0] if not people.is_empty() else null
	return [shown]


func _build() -> void:
	_build_list("New person", ask_for_new)
	_build_sheet()


func ask_for_new() -> void:
	StoryAsk.open(
		desk,
		"Somebody new",
		"What are they called?",
		"",
		func(name: String) -> void: desk.go_to(desk.maker.add_person(name))
	)


func _refresh_list() -> void:
	CandlelitStyles.clear(_list)
	for person in desk.world().people:
		var uses := desk.world().uses_of(person).size()
		var note := person.calling if uses > 0 else "Not in the game yet"
		if person in desk.document.dirty_files():
			note += ", not saved"
		_add_row(person, person, StoryWorld.title_of(person), note, open.bind(person))
	if shown != null:
		_refresh_uses()


func _rebuild() -> void:
	CandlelitStyles.clear(_sheet)
	var person := shown as PersonDefinition
	if person == null:
		return
	var box := StoryLook.box(StoryLook.panel(_sheet, StoryLook.CARD_PANEL), 12)
	StoryForm.fill(box, desk, person)
	var under := StoryLook.box(StoryLook.panel(_sheet, StoryLook.CARD_PANEL), 4)
	StoryLook.label(under, "Where they are", CandlelitStyles.INK_HEADING_LABEL)
	_uses = StoryLook.box(under, 2) as VBoxContainer


func _refresh_uses() -> void:
	CandlelitStyles.clear(_uses)
	var person := shown as PersonDefinition
	var uses := desk.world().uses_of(person)
	for use in uses:
		var kind := "Place"
		if use is QuestDefinition:
			kind = "Quest"
		elif use is VisitorNeed:
			kind = "At the stall"
		var text := "%s: %s" % [kind, StoryWorld.title_of(use)]
		var line := StoryLook.button(_uses, text, desk.go_to.bind(use))
		line.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if uses.is_empty():
		StoryLook.label(_uses, "Nowhere yet. Pick them in a quest or for a visitor.")
		StoryLook.button(_uses, "Delete", _delete.bind(person))


func _delete(person: PersonDefinition) -> void:
	if desk.maker.delete_person(person):
		desk.told.emit("%s is gone. Undo brings them back." % StoryWorld.title_of(person))
