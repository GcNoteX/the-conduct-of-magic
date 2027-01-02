@tool
class_name ProblemList
extends VBoxContainer

## What is wrong or odd about the draft on screen, in plain words, the worst first

const HEIGHT := 190.0
const COLOURS: Dictionary[WorkshopProblem.Level, Color] = {
	WorkshopProblem.Level.STOP: WorkshopStyle.BAD,
	WorkshopProblem.Level.WARNING: CandlelitStyles.GOLD,
	WorkshopProblem.Level.NOTE: WorkshopStyle.QUIET,
}

var _rows: VBoxContainer
var _heading: Label


func _ready() -> void:
	var card := WorkshopStyle.add_card(self, "", true)
	_heading = CandlelitStyles.add_label(card, "", CandlelitStyles.HEADING_LABEL)
	_rows = WorkshopStyle.add_scroll(card, 4)


## Says in one line whether the draft can be saved and what that would break, and then why.
## `lists_losses` is for pages that don't list what unsaved changes do themselves.
func show_state(
	problems: Array[WorkshopProblem],
	item: WorkshopItem,
	runner: StudyRunner,
	lists_losses: bool = false
) -> void:
	CandlelitStyles.clear(_rows)
	var losses: Array[Dictionary] = []
	if runner.impact != null:
		losses = runner.impact.losses()
	var stops := _count(problems, WorkshopProblem.Level.STOP)
	var warnings := _count(problems, WorkshopProblem.Level.WARNING)
	if stops > 0:
		var fixes := PlainWords.count(stops, "thing to fix", "things to fix")
		_say("%s before it can be saved" % fixes, WorkshopStyle.BAD)
	elif runner.is_busy() and (item.is_changed() or not losses.is_empty()):
		_say("Checking what changes…", WorkshopStyle.QUIET)
		losses = []
	elif not losses.is_empty():
		_say("Saving would break something", WorkshopStyle.BAD)
		if not lists_losses:
			_add("What breaks is in red under “What your changes do”.", WorkshopStyle.BAD)
	elif warnings > 0:
		_say(
			PlainWords.count(warnings, "thing to look at", "things to look at"),
			CandlelitStyles.GOLD
		)
	else:
		_say("Ready to save" if item.is_changed() else "All good", WorkshopStyle.GOOD)
	if lists_losses and stops == 0:
		for line in losses:
			_add(line.text, WorkshopStyle.BAD)
	for problem in problems:
		_add(problem.text, COLOURS[problem.level])
	if _rows.get_child_count() == 0 and not runner.is_busy():
		WorkshopStyle.add_small(_rows, "Nothing looks wrong.")


func heading() -> String:
	return _heading.text


func _count(problems: Array[WorkshopProblem], level: WorkshopProblem.Level) -> int:
	return problems.filter(func(p: WorkshopProblem) -> bool: return p.level == level).size()


func _say(text: String, colour: Color) -> void:
	_heading.text = text
	_heading.add_theme_color_override("font_color", colour)


func _add(words: String, colour: Color) -> void:
	var row := WorkshopStyle.add_row(_rows, 8)
	var mark := WorkshopStyle.add_small(row, "•", colour)
	mark.autowrap_mode = TextServer.AUTOWRAP_OFF
	var text := WorkshopStyle.add_small(row, words, colour)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
