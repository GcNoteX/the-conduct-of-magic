class_name TownHud
extends Control

## The heads-up display of the town: keeps the layouts, shows the one the player picked, and
## passes on what happens in it. Changing layout keeps the run, what is open and what is picked.

## The room for the map or the panels changed
signal moved
## The bag or the quests were opened, or closed again
signal drawer_moved(is_open: bool)

var ledger := HudLedger.new()
var layout := InterfacePreferences.Hud.SIDEBAR
## Every layout, in the order of InterfacePreferences.Hud
var views: Array[HudView] = []

## What was open last, for the key that opens it again
var _last_part := HudView.Part.BAG


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	views = [SidebarView.new(), BarView.new(), KeepsakesView.new()]
	for new_view in views:
		new_view.ledger = ledger
		new_view.hide()
		add_child(new_view)
		new_view.moved.connect(_on_view_moved.bind(new_view))
	view().show()


func view() -> HudView:
	return views[layout]


func sidebar_view() -> SidebarView:
	return views[InterfacePreferences.Hud.SIDEBAR] as SidebarView


func show_session(session: TownSession) -> void:
	ledger.show_session(session)
	view().show_session()


## Switches to another layout at once, with the same thing open
func show_layout(new_layout: InterfacePreferences.Hud) -> void:
	if new_layout == layout:
		return
	var open_part := view().part
	view().open(HudView.Part.NONE)
	view().hide()
	layout = new_layout
	# Opening before showing skips the sliding
	view().open(open_part)
	view().show()
	if ledger.session != null:
		view().show_session()
	moved.emit()


func refresh() -> void:
	view().refresh()


func pass_time(tick: float) -> void:
	view().pass_time(tick)


func open(part: HudView.Part) -> void:
	if part != HudView.Part.NONE:
		_last_part = part
	var was_open := view().part != HudView.Part.NONE
	view().open(part)
	_tell_drawer(was_open)


func toggle() -> void:
	if view().part != HudView.Part.NONE:
		_last_part = view().part
	var was_open := view().part != HudView.Part.NONE
	view().toggle(_last_part)
	_tell_drawer(was_open)


func part() -> HudView.Part:
	return view().part


func _tell_drawer(was_open: bool) -> void:
	var is_open := view().part != HudView.Part.NONE
	if is_open != was_open:
		drawer_moved.emit(is_open)


func _on_view_moved(from: HudView) -> void:
	if from == view():
		moved.emit()
