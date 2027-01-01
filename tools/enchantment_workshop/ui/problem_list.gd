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


func show_problems(problems: Array[WorkshopProblem]) -> void:
	CandlelitStyles.clear(_rows)
	var stops := 0
	var warnings := 0
	for problem in problems:
		stops += int(problem.level == WorkshopProblem.Level.STOP)
		warnings += int(problem.level == WorkshopProblem.Level.WARNING)
		var row := WorkshopStyle.add_row(_rows, 8)
		var colour := COLOURS[problem.level]
		var mark := WorkshopStyle.add_small(row, "•", colour)
		mark.autowrap_mode = TextServer.AUTOWRAP_OFF
		var text := WorkshopStyle.add_small(row, problem.text, colour)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_heading.text = "Ready to save"
	if stops > 0:
		_heading.text = (
			"%s before it can be saved" % PlainWords.count(stops, "thing to fix", "things to fix")
		)
	elif warnings > 0:
		_heading.text = PlainWords.count(warnings, "thing to look at", "things to look at")
	_heading.add_theme_color_override(
		"font_color",
		(
			WorkshopStyle.BAD
			if stops > 0
			else CandlelitStyles.GOLD if warnings > 0 else WorkshopStyle.GOOD
		)
	)
	if problems.is_empty():
		WorkshopStyle.add_small(_rows, "Nothing looks wrong.")
