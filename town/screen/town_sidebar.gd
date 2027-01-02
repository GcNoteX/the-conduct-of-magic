class_name TownSidebar
extends PanelContainer

## A drawer beside the map with everything: the time, gold, energy, quests, what people asked for
## at a stall, and the bag. SidebarView slides it in and out.

signal wants_to_close

var ledger: HudLedger

var _status: TownStatus
var _jobs: JobList
var _bag: BagSection


func _ready() -> void:
	mouse_force_pass_scroll_events = false
	var back := StyleBoxFlat.new()
	back.bg_color = CandlelitStyles.NIGHT
	back.set_content_margin_all(24)
	add_theme_stylebox_override("panel", back)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	add_child(box)
	_status = TownStatus.new()
	box.add_child(_status)
	CandlelitStyles.add_button(_status.top, "Save and leave", ledger.wants_menu.emit)
	CandlelitStyles.add_button(_status.top, "Close", wants_to_close.emit)
	CandlelitStyles.add_button(box, "Rest here", ledger.wants_rest.emit)
	CandlelitStyles.add_label(box, "Quests and requests", CandlelitStyles.HEADING_LABEL)
	_jobs = JobList.new()
	_jobs.ledger = ledger
	box.add_child(_jobs)
	_bag = BagSection.new()
	_bag.ledger = ledger
	box.add_child(_bag)
	ledger.changed.connect(_bag.refresh)


func show_session(session: TownSession) -> void:
	_status.show_session(session)
	refresh()


func pass_time(tick: float) -> void:
	_status.pass_time(tick)


func refresh() -> void:
	_status.refresh()
	_jobs.refresh()
	_bag.refresh()
