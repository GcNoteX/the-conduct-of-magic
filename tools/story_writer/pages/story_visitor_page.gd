@tool
class_name StoryVisitorPage
extends StoryPage

## Everybody who may come to a stall, by stall, and what the open one says and wants

signal wants_play(visitor: VisitorNeed)
signal wants_try(thing: Resource)

var _find: LineEdit


func _sign() -> Array:
	var visitors := desk.world().visitors
	if shown == null or shown not in visitors:
		shown = visitors[0] if not visitors.is_empty() else null
	return [shown]


func _build() -> void:
	var side := _build_list("New visitor", ask_for_new)
	_find = StoryLineView.add_line(side, desk.document)
	_find.placeholder_text = "Find…"
	side.move_child(_find, 1)
	_find.text_changed.connect(func(_words: String) -> void: _refresh_list())
	_build_sheet()


func ask_for_new() -> void:
	var picker := StoryPicker.new(desk, "Who comes by?")
	for person in desk.world().people:
		if person.figure != null:
			picker.add_option(person.display_name, person, person, person.calling)
	picker.picked.connect(
		func(person: PersonDefinition) -> void:
			var stalls := desk.world().town.stalls.slice(0, 1)
			desk.go_to(desk.maker.add_visitor(person, stalls))
	)
	desk.wants_sheet.emit(picker)


func _refresh_list() -> void:
	CandlelitStyles.clear(_list)
	var words := _find.text.strip_edges().to_lower()
	var nowhere := desk.world().visitors.filter(
		func(v: VisitorNeed) -> bool: return desk.world().stalls_of(v).is_empty()
	)
	_add_group("At no stall", nowhere, words)
	for stall in desk.world().town.stalls:
		_add_group(stall.display_name, stall.visitors, words)


func _add_group(title: String, visitors: Array, words: String) -> void:
	var shown_ones := visitors.filter(
		func(v: VisitorNeed) -> bool: return words.is_empty() or words in _search_text(v)
	)
	if shown_ones.is_empty():
		return
	StoryLook.label(_list, "%s, %d" % [title, shown_ones.size()], CandlelitStyles.SOFT_LABEL)
	for visitor: VisitorNeed in shown_ones:
		var name := visitor.person.display_name if visitor.person != null else "Nobody"
		if visitor in desk.document.dirty_files():
			name += " (not saved)"
		var said := StoryWorld.title_of(visitor)
		_add_row(visitor, visitor.person, name, said, open.bind(visitor))


func _search_text(visitor: VisitorNeed) -> String:
	var name := visitor.person.display_name if visitor.person != null else ""
	var wanted := ""
	if visitor.wanted != null and (visitor.wanted.goods != null or visitor.wanted.wish != null):
		wanted = visitor.wanted.describe()
	return ("%s %s %s" % [name, visitor.words, wanted]).to_lower()


func _rebuild() -> void:
	CandlelitStyles.clear(_sheet)
	var visitor := shown as VisitorNeed
	if visitor == null:
		CandlelitStyles.add_text(
			_sheet, "Nobody comes by yet. Add somebody on the left.", CandlelitStyles.INK_LABEL
		)
		return
	var top := StoryLook.box(_sheet, 8, true)
	StoryLook.label(top, "Somebody at the stall", CandlelitStyles.INK_HEADING_LABEL)
	StoryLook.gap(top)
	StoryLook.button(top, "Play it here", wants_play.emit.bind(visitor), CandlelitStyles.INK_BUTTON)
	StoryLook.button(
		top, "Try it in the game", wants_try.emit.bind(visitor), CandlelitStyles.GOLD_BUTTON
	)
	StoryLook.button(top, "Copy", func() -> void: desk.go_to(desk.maker.copy_visitor(visitor)))
	StoryLook.button(top, "Delete", _delete.bind(visitor))
	var card := StoryLook.box(StoryLook.panel(_sheet, StoryLook.CARD_PANEL), 12)
	StoryForm.fill(card, desk, visitor)


func _delete(visitor: VisitorNeed) -> void:
	desk.maker.delete_visitor(visitor)
	desk.told.emit("The visitor is gone. Undo brings them back.")
