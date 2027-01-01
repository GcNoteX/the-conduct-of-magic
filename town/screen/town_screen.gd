class_name TownScreen
extends Control

## The town prototype: walk the map, help people, and earn enough to buy the house. It passes
## time, opens the right panel for what the player does, and saves each morning, after a rest
## and on leaving. The rules are in TownSession.

const MAIN_MENU_SCENE := "res://menus/main_menu.tscn"
## Game minutes that pass each second
const WALKING_SPEED := 2.5
const ENCHANTING_SPEED := 0.5
const SIDEBAR_WIDTH := 660.0
const STATUS_WIDTH := 340.0
const SLIDE_SECONDS := 0.25
const INTRO := (
	"You have a bag, a little gold and two enchantments. People around Hollowmere need things:"
	+ " some want an item enchanted, some just want it brought to them. Earn 1,000 gold and buy"
	+ " the house in town.\n\nClick the map to walk there, and press M to see all of it. Click"
	+ " somebody to hear what they need. A “!” means there’s no rush. A red ring and an hourglass"
	+ " mean they’ll leave when the ring runs out."
)
const ALREADY_ENCHANTED := "It already has %s. You can add to it or change it"

@export var town: TownDefinition

var session: TownSession
## Off in tests, so they don't touch the player's save
var saves_progress := true

var _map: TownMap
var _cursor: TownCursor
var _sidebar: TownSidebar
## What stays visible while the sidebar is closed
var _corner: PanelContainer
var _status: TownStatus
var _open_button: Button
var _grid_button: Button
var _whole_button: Button
var _song_button: Button
var _toast: TownToast
var _sliding: Tween
## How far the sidebar is out, from 0 to 1
var _sidebar_out := 0.0:
	set(value):
		_sidebar_out = value
		_lay_out()
var _shade: ColorRect
var _place_panel: PlacePanel
var _request_panel: RequestPanel
var _rest_panel: RestPanel
var _notice: TownNotice
var _enchanting: EnchantingScreen
var _open_panel: Control
var _enchanted_item: CarriedGoods
var _refresh_queued := false

@onready var _music: MusicPlaylist = $Music


## Where somebody has to stand to use a place or talk to a person
static func spot_of(thing: Resource) -> Vector2:
	if thing is PlaceDefinition:
		return (thing as PlaceDefinition).position
	return (thing as TownRequest).definition.position


func _ready() -> void:
	theme = CandlelitStyles.THEME
	_build_ui()
	var saved := TownSaves.read() if saves_progress else null
	start(saved)
	var choices: Dictionary[String, Callable] = {"Begin": _close_panel}
	var words := INTRO
	if saved != null:
		words = "You left off on %s." % saved.summary().to_lower()
		choices = {"Carry on": _close_panel, "Start again from day 1": _start_again}
	_open(_notice)
	_notice.open("Hollowmere", words, choices)


func start(run: TownRun) -> void:
	session = TownSession.new(town, run)
	session.changed.connect(_queue_refresh)
	session.announced.connect(_on_announced)
	session.morning_came.connect(_on_morning)
	session.travel.walk_ended.connect(_queue_refresh)
	session.travel.ran_out_of_energy.connect(_on_rest_wanted)
	_cursor.session = session
	_map.show_session(session)
	_sidebar.show_session(session)
	_status.show_session(session)


func _process(delta: float) -> void:
	if _enchanting.visible:
		session.advance(delta * ENCHANTING_SPEED)
		_enchanting.show_time(TownClock.clock_text(session.run.minutes))
	elif _open_panel == null and session.travel.is_walking():
		session.travel.walk(delta * WALKING_SPEED)


func _start_again() -> void:
	start(null)
	_close_panel()


func _queue_refresh() -> void:
	# The clock changes every frame; the lists only need it when something else did
	if session.travel.is_walking() or _enchanting.visible or _rest_panel.is_asleep():
		var tick := RestPanel.TICK if _rest_panel.is_asleep() else TownClock.TICK
		_sidebar.pass_time(tick)
		_status.pass_time(tick)
	elif not _refresh_queued:
		_refresh_queued = true
		_refresh.call_deferred()


func _refresh() -> void:
	_refresh_queued = false
	_refresh_sidebar()
	if _open_panel == _place_panel:
		_place_panel.refresh()
		if session.has_house() and session.run.minutes == session.run.house_bought_at:
			_show_win()
	elif _open_panel == _request_panel:
		_request_panel.refresh()


func _refresh_sidebar() -> void:
	_sidebar.refresh()
	_status.refresh()
	var taken := session.run.requests.filter(
		func(r: TownRequest) -> bool: return r.state == TownRequest.State.TAKEN
	)
	_open_button.text = "Bag and requests (%d)" % taken.size()


func _on_announced(text: String) -> void:
	_toast.tell(text)
	_refresh_sidebar.call_deferred()


func _save() -> void:
	if saves_progress:
		TownSaves.write(session.run)


# The sidebar


func is_sidebar_open() -> bool:
	return _sidebar_out > 0.5


func open_sidebar(is_open: bool) -> void:
	if _sliding != null:
		_sliding.kill()
	_sliding = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_sliding.tween_property(self, "_sidebar_out", 1.0 if is_open else 0.0, SLIDE_SECONDS)


func _on_toggle_wanted() -> void:
	open_sidebar(not is_sidebar_open())


func _on_grid_toggled() -> void:
	_map.shows_grid = not _map.shows_grid
	_grid_button.set_pressed_no_signal(_map.shows_grid)


func _show_whole(is_whole: bool) -> void:
	if _map.shows_whole != is_whole:
		_map.shows_whole = is_whole
	_whole_button.set_pressed_no_signal(is_whole)


## The map takes whatever the sidebar leaves
func _lay_out() -> void:
	_map.offset_right = -SIDEBAR_WIDTH * _sidebar_out
	_sidebar.offset_left = -SIDEBAR_WIDTH * _sidebar_out
	_sidebar.offset_right = SIDEBAR_WIDTH * (1.0 - _sidebar_out)
	_sidebar.visible = _sidebar_out > 0.0
	_corner.visible = not is_sidebar_open()


# Walking


## Clicking somebody in range talks to them, and clicking anybody else walks there. Arriving
## opens nothing by itself.
func _on_picked_thing(thing: Resource) -> void:
	if session.is_at(spot_of(thing)):
		session.travel.stop_walking()
		_use(thing)
	else:
		_walk_to(spot_of(thing))


func _use(thing: Resource) -> void:
	if thing is PlaceDefinition:
		_open(_place_panel)
		_place_panel.open(session, thing)
	elif (thing as TownRequest).is_open():
		_open(_request_panel)
		_request_panel.open(session, thing)


func _walk_to(point: Vector2) -> void:
	_show_whole(false)
	var route := session.travel.plan_route(point)
	if route == null:
		_toast.tell("There’s no way to walk there.")
	elif session.run.energy < 1.0:
		_on_rest_wanted()
	else:
		session.travel.start_walking(route)


func _on_stopped() -> void:
	session.travel.stop_walking()


func _on_morning() -> void:
	_toast.tell("It’s the morning of day %d. There are fresh goods." % session.day())
	_save()


# Panels


func _open(panel: Control) -> void:
	_close_panel()
	_open_panel = panel
	_shade.show()
	panel.show()
	_cursor.enabled = false


func _close_panel() -> void:
	if _open_panel != null:
		_open_panel.hide()
	_open_panel = null
	_shade.hide()
	_cursor.enabled = true
	_queue_refresh()


func _on_rest_wanted() -> void:
	if _rest_panel.is_asleep():
		return
	session.travel.stop_walking()
	_open(_rest_panel)
	_rest_panel.open(session)


func _on_rest_closed() -> void:
	_close_panel()
	_save()


func _on_visit_wanted(request: TownRequest) -> void:
	if _rest_panel.is_asleep():
		return
	_close_panel()
	_on_picked_thing(request)


func _on_enchant_wanted(carried: CarriedGoods) -> void:
	if _rest_panel.is_asleep():
		return
	_close_panel()
	session.travel.stop_walking()
	_enchanted_item = carried
	_cursor.enabled = false
	_enchanting.show()
	_enchanting.open(
		carried.goods.display_name,
		_brief_for(carried),
		session.board_for(carried),
		session.reagents_for(carried),
		session.run.designs
	)


## What is on an item already, and what people who asked for this kind of item want on it
func _brief_for(carried: CarriedGoods) -> String:
	var out: PackedStringArray = []
	if carried.design != null:
		out.append(ALREADY_ENCHANTED % carried.enchantments_text())
	for request in session.run.requests:
		var definition := request.definition
		var is_wanted := definition.goods == carried.goods and definition.wish != null
		if request.state == TownRequest.State.TAKEN and is_wanted:
			out.append("%s wants %s" % [definition.person.display_name, definition.wish.describe()])
	return ". ".join(out) + "." if not out.is_empty() else ""


func _on_enchanted(design: EnchantingDesign) -> void:
	_close_enchanting()
	session.enchant(_enchanted_item, design)
	_toast.tell("You made this: %s." % _enchanted_item.describe().to_lower())


func _close_enchanting() -> void:
	_enchanting.hide()
	_cursor.enabled = true
	_queue_refresh()


func _show_win() -> void:
	var run := session.run
	_open(_notice)
	_notice.open(
		"The house is yours",
		(
			"You bought it at %s on day %d. Requests done: %d. Missed: %d. Gold earned: %s."
			% [
				TownClock.clock_text(run.house_bought_at),
				session.day(),
				run.helped,
				run.missed,
				CandlelitStyles.number(run.earned)
			]
		),
		{"Keep playing": _close_panel, "Start again from day 1": _start_again}
	)
	_save()


func _leave() -> void:
	_save()
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var backdrop := ColorRect.new()
	backdrop.color = CandlelitStyles.NIGHT
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	_map = TownMap.new()
	_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_map)
	_sidebar = TownSidebar.new()
	_sidebar.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	add_child(_sidebar)
	_shade = ColorRect.new()
	_shade.color = Color(CandlelitStyles.NIGHT, 0.6)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.hide()
	_map.add_child(_shade)
	_build_corner()
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map.add_child(centre)
	_place_panel = PlacePanel.new()
	_request_panel = RequestPanel.new()
	_rest_panel = RestPanel.new()
	_notice = TownNotice.new()
	for panel: Control in [_place_panel, _request_panel, _rest_panel, _notice]:
		centre.add_child(panel)
		panel.hide()
	_build_switches()
	_toast = TownToast.new()
	_toast.set_anchors_and_offsets_preset(
		Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 40
	)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_map.add_child(_toast)
	_enchanting = EnchantingScreen.new()
	add_child(_enchanting)
	_enchanting.hide()
	_cursor = TownCursor.new(_map)
	add_child(_cursor)
	_cursor.picked_thing.connect(_on_picked_thing)
	_cursor.picked_ground.connect(_walk_to)
	_cursor.stopped.connect(_on_stopped)
	_cursor.wants_grid.connect(_on_grid_toggled)
	_cursor.wants_whole.connect(_show_whole)
	_cursor.wants_sidebar.connect(_on_toggle_wanted)
	_sidebar.wants_to_close.connect(_on_toggle_wanted)
	_sidebar.wants_rest.connect(_on_rest_wanted)
	_sidebar.wants_menu.connect(_leave)
	_sidebar.wants_to_enchant.connect(_on_enchant_wanted)
	_sidebar.wants_to_visit.connect(_on_visit_wanted)
	_place_panel.closed.connect(_close_panel)
	_place_panel.wants_rest.connect(_on_rest_wanted)
	_request_panel.closed.connect(_close_panel)
	_rest_panel.closed.connect(_on_rest_closed)
	_enchanting.enchanted.connect(_on_enchanted)
	_enchanting.put_away.connect(_close_enchanting)
	_lay_out()


func _build_corner() -> void:
	_corner = PanelContainer.new()
	_corner.custom_minimum_size.x = STATUS_WIDTH
	_corner.set_anchors_and_offsets_preset(
		Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 20
	)
	_corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_map.add_child(_corner)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_corner.add_child(box)
	_status = TownStatus.new()
	box.add_child(_status)
	_open_button = CandlelitStyles.add_button(box, "", _on_toggle_wanted)
	_open_button.tooltip_text = "Tab"


## The small buttons in the bottom corner of the map
func _build_switches() -> void:
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, 20)
	row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_map.add_child(row)
	_song_button = CandlelitStyles.add_button(row, "Next song", _music.skip)
	_music.track_changed.connect(_on_track_changed)
	_on_track_changed(_music.current())
	var music_button := CandlelitStyles.add_button(
		row, "Music", func() -> void: _music.set_on(not _music.is_on())
	)
	music_button.toggle_mode = true
	music_button.set_pressed_no_signal(true)
	_whole_button = CandlelitStyles.add_button(
		row, "Whole map", func() -> void: _show_whole(not _map.shows_whole)
	)
	_whole_button.toggle_mode = true
	_whole_button.tooltip_text = "M, or the mouse wheel. Click anywhere on it to walk there."
	_grid_button = CandlelitStyles.add_button(row, "Grid", _on_grid_toggled)
	_grid_button.toggle_mode = true
	_grid_button.tooltip_text = "G. Each square is %d minutes on a road." % TownMap.GRID_MINUTES


func _on_track_changed(track: MusicTrack) -> void:
	_song_button.disabled = not _music.is_on()
	_song_button.tooltip_text = track.credit() if track != null else ""
