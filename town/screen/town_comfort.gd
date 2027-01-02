class_name TownComfort
extends Node

## The extra ways to get around the town: the keys, the list of places to go to, hurrying,
## the key ring for the panels, and remembering how the map was left. TownScreen makes one and
## stays in charge of what opens; this only asks it.

signal wants_back
signal wants_to_use
signal wants_to_go(spot: MapSpot)
signal is_too_tired
## Something worth telling the player in a line
signal says(text: String)

const SPEED_UP := 3.0
const HURRY_ON := "You’ll hurry from now on. Shift does it for a moment."
const HURRY_OFF := "Back to an easy pace. Hold Shift to hurry."
const HURRY_HINT := "A long walk. Hold Shift to hurry, or press H to always do."
## Minutes of walking from which hurrying is worth a word
const LONG_WALK := 15.0
const HUD_NAMES: Dictionary[InterfacePreferences.Hud, String] = {
	InterfacePreferences.Hud.SIDEBAR: "Drawer at the side",
	InterfacePreferences.Hud.BAR: "Bar along the top",
	InterfacePreferences.Hud.KEEPSAKES: "Notebook and bag",
}
const STALL_NAMES: Dictionary[InterfacePreferences.Stall, String] = {
	InterfacePreferences.Stall.CARD: "Sheet and cards",
	InterfacePreferences.Stall.BUBBLE: "Speech bubble and bag",
	InterfacePreferences.Stall.SHELF: "Shelf at the side",
}

var ring: KeyRing
var list: GoToList

var _map: TownMap
var _hud: TownHud
var _stall: StallScreen
var _cursor: TownCursor
var _mover: MapMover
var _session: TownSession
var _hurry_button: Button
var _list_button: Button
## Whether what is open is remembered. Off in tests, like saving.
var _remembers := false


func _init(map: TownMap, hud: TownHud, stall: StallScreen, cursor: TownCursor) -> void:
	_map = map
	_hud = hud
	_stall = stall
	_cursor = cursor


func _ready() -> void:
	_mover = MapMover.new(_map, _cursor)
	_mover.is_too_tired.connect(is_too_tired.emit)
	add_child(_mover)
	var keys := TownHotkeys.new(_cursor)
	keys.wants_back.connect(wants_back.emit)
	keys.wants_to_use.connect(wants_to_use.emit)
	keys.wants_bag.connect(_open_by_key.bind(HudView.Part.BAG))
	keys.wants_quests.connect(_open_by_key.bind(HudView.Part.QUESTS))
	keys.wants_list.connect(_toggle_list)
	keys.wants_hurry.connect(_toggle_hurry)
	keys.wants_layout.connect(_cycle_layout)
	add_child(keys)
	Settings.interface.changed.connect(_apply)


func _input(event: InputEvent) -> void:
	if PanelEaser.is_second_click(event):
		get_viewport().set_input_as_handled()


## Adds the small buttons for the list and for hurrying to the front of a row, and the list
## above it
func build_buttons(row: HBoxContainer, above: Control) -> void:
	_list_button = CandlelitStyles.add_button(row, "Go to", _toggle_list)
	_list_button.tooltip_text = "L. Walk somewhere by name."
	_list_button.toggle_mode = true
	_hurry_button = CandlelitStyles.add_button(row, "Hurry", _toggle_hurry)
	_hurry_button.tooltip_text = "H, or hold Shift. Walks take as long, but you see them faster."
	_hurry_button.toggle_mode = true
	row.move_child(_hurry_button, 0)
	row.move_child(_list_button, 0)
	list = GoToList.new()
	list.set_anchors_and_offsets_preset(
		Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 20
	)
	list.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	list.grow_vertical = Control.GROW_DIRECTION_BEGIN
	list.offset_bottom = -84.0
	list.hide()
	above.add_child(list)
	list.picked.connect(_on_picked)
	_apply()


func show_session(session: TownSession) -> void:
	_session = session
	_mover.session = session


## Opens what was open last time, and keeps remembering it from now on
func remember() -> void:
	_remembers = true
	var wishes := Settings.interface
	if not wishes.remembers_open:
		return
	_map.shows_grid = wishes.shows_grid
	_map.set_zoomed_out(wishes.zoomed_out)
	_hud.open(clampi(wishes.open_part, 0, HudView.Part.size() - 1) as HudView.Part)


func _exit_tree() -> void:
	_note_down()


## How many times faster than usual walks are shown
func speed() -> float:
	return SPEED_UP if TownHotkeys.is_hurrying() else 1.0


## Tells the player once about hurrying, when there is a long way ahead
func mention_hurrying(route: TownRoute) -> void:
	var wishes := Settings.interface
	if wishes.knows_hurrying or route.total_minutes() < LONG_WALK:
		return
	wishes.knows_hurrying = true
	if not TownHotkeys.is_hurrying():
		says.emit(HURRY_HINT)


## Closes the list, the drawer or the whole map, whichever is on top. Returns whether there was
## anything to close.
func close_top() -> bool:
	if list.visible and not PanelEaser.is_leaving(list):
		close_list()
	elif _hud.part() != HudView.Part.NONE:
		_hud.open(HudView.Part.NONE)
		ring.target = null
	elif _map.shows_whole:
		_cursor.wants_whole.emit(false)
	else:
		return false
	return true


func close_list() -> void:
	_list_button.set_pressed_no_signal(false)
	if not PanelEaser.is_leaving(list):
		PanelEaser.ease_out(list)
	if ring.target == list:
		ring.target = null


## Puts the arrow keys in charge of a panel, or back in charge of the map if it's null
func give_keys_to(panel: Control) -> void:
	ring.target = panel


func _note_down() -> void:
	if not _remembers or not Settings.interface.remembers_open:
		return
	Settings.interface.open_part = _hud.part()
	Settings.interface.shows_grid = _map.shows_grid
	Settings.interface.zoomed_out = _map.zoomed_out()


func _apply() -> void:
	_hud.show_layout(Settings.interface.hud)
	if _stall.view() != _stall.views[Settings.interface.stall]:
		_stall.show_layout(Settings.interface.stall)
	_hurry_button.set_pressed_no_signal(Settings.interface.hurries)


## A key opens a part of the HUD with the ring in it, and closes it again
func _open_by_key(part: HudView.Part) -> void:
	var is_closing := _hud.part() == part and ring.target != null
	_hud.open(HudView.Part.NONE if is_closing else part)
	ring.target = null if is_closing else _hud.view().open_drawer()
	if not is_closing:
		ring.begin()


func _toggle_list() -> void:
	if not PanelEaser.is_leaving(list):
		close_list()
		return
	list.open(_session)
	PanelEaser.ease_in(list)
	_list_button.set_pressed_no_signal(true)
	ring.target = list


func _on_picked(spot: MapSpot) -> void:
	close_list()
	wants_to_go.emit(spot)


func _toggle_hurry() -> void:
	Settings.interface.knows_hurrying = true
	Settings.interface.hurries = not Settings.interface.hurries
	says.emit(HURRY_ON if Settings.interface.hurries else HURRY_OFF)


## Goes through the layouts of whatever is in front
func _cycle_layout(step: int) -> void:
	if _stall.visible:
		Settings.interface.cycle_stall(step)
		says.emit("Stall: %s" % STALL_NAMES[Settings.interface.stall])
	else:
		Settings.interface.cycle_hud(step)
		says.emit("Layout: %s" % HUD_NAMES[Settings.interface.hud])
