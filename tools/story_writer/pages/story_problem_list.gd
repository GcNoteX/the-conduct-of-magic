@tool
class_name StoryProblemList
extends PanelContainer

## Everything that is missing or can't happen, in plain words, by what it's about. A click goes to
## the field that puts it right.

signal wants_to_close

const WIDTH := 350.0

var _desk: StoryDesk
var _rows: VBoxContainer


func set_up(desk: StoryDesk) -> void:
	_desk = desk
	theme_type_variation = StoryLook.SIDE_PANEL
	custom_minimum_size.x = WIDTH
	var box := StoryLook.box(self, 8)
	var top := StoryLook.box(box, 8, true)
	StoryLook.label(top, "To look at", CandlelitStyles.HEADING_LABEL)
	StoryLook.gap(top)
	StoryLook.button(top, "Close", wants_to_close.emit, StoryLook.ROW_BUTTON)
	_rows = StoryLook.box(StoryLook.scroll(box), 4) as VBoxContainer
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func refresh() -> void:
	CandlelitStyles.clear(_rows)
	var groups: Array[Array] = [
		["Would trouble a player", []], ["Worth a look", []], ["In drafts", []]
	]
	for problem in _desk.problems:
		if problem.is_in_draft():
			groups[2][1].append(problem)
		else:
			groups[0 if problem.is_serious() else 1][1].append(problem)
	for group in groups:
		_add_group(group[0], group[1])
	if _desk.problems.is_empty():
		CandlelitStyles.add_text(
			_rows,
			"Nothing. Everything can be reached, made and finished.",
			CandlelitStyles.SOFT_LABEL
		)


func _add_group(title: String, problems: Array) -> void:
	if problems.is_empty():
		return
	StoryLook.label(_rows, "%s, %d" % [title, problems.size()], CandlelitStyles.SOFT_LABEL)
	for problem: StoryProblem in problems:
		var row := StoryLook.button(
			_rows,
			"%s\n%s" % [_name_of(problem.home), problem.text],
			_desk.go_to.bind(problem.home, problem.thing, problem.property),
			StoryLook.ROW_BUTTON
		)
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _name_of(home: Resource) -> String:
	if home is VisitorNeed:
		var name: String = home.person.display_name if home.person != null else "A visitor"
		return "%s: “%s”" % [name, StoryWorld.first_words(home.words, 24)]
	return StoryWorld.title_of(home)
