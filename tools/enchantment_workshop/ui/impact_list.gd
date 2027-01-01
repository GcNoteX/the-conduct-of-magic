@tool
class_name ImpactList
extends VBoxContainer

## What unsaved changes do to what can be made, before anything is saved

const COLOURS: Dictionary[ImpactReport.Turn, Color] = {
	ImpactReport.Turn.GAINED: WorkshopStyle.GOOD,
	ImpactReport.Turn.LOST: WorkshopStyle.BAD,
	ImpactReport.Turn.SHIFTED: WorkshopStyle.QUIET,
}


func show_impact(impact: ImpactReport, is_busy: bool) -> void:
	CandlelitStyles.clear(self)
	if is_busy:
		WorkshopStyle.add_small(self, "Checking what changes…")
	elif impact == null:
		WorkshopStyle.add_small(self, "Nothing. What can be made is the same as in the game now.")
	elif impact.lines.is_empty():
		WorkshopStyle.add_small(
			self, "The board grows differently, but everything can be made just as before."
		)
	else:
		for line in impact.lines:
			WorkshopStyle.add_small(self, line.text, COLOURS[line.turn])
