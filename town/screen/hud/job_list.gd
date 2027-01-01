class_name JobList
extends ScrollContainer

## The quests and requests as a list of faces and tasks. Every layout of the HUD uses it.

const FACE_SIZE := 52
const ROW_HEIGHT := 64.0
const NOTHING := "Nothing yet. People with a “!” have something going on."

var ledger: HudLedger
## Whether it lies on parchment instead of on dark
var is_on_paper := false

var _rows: VBoxContainer
## What is listed now, to leave it alone while nothing changes
var _listed: PackedStringArray = []


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	mouse_force_pass_scroll_events = false
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 8)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(_rows)


func refresh() -> void:
	var jobs := ledger.jobs()
	var listing: PackedStringArray = ["paper" if is_on_paper else "dark"]
	for job in jobs:
		listing.append("%s|%s" % [job.person.id, job.text])
	if listing == _listed:
		return
	_listed = listing
	CandlelitStyles.clear(_rows)
	if jobs.is_empty():
		var soft := CandlelitStyles.INK_SOFT_LABEL if is_on_paper else CandlelitStyles.SOFT_LABEL
		CandlelitStyles.add_text(_rows, NOTHING, soft)
	for job in jobs:
		_add_row(job)


func _add_row(job: HudJob) -> void:
	var variation := CandlelitStyles.SLIP_BUTTON if is_on_paper else CandlelitStyles.SMALL_BUTTON
	var button := CandlelitStyles.add_button(_rows, job.text, job.action, variation)
	button.icon = job.person.face
	button.add_theme_constant_override("icon_max_width", FACE_SIZE)
	button.add_theme_constant_override("h_separation", 12)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.custom_minimum_size.y = ROW_HEIGHT
