class_name TownScreen
extends Control

## The town prototype: walk the map, help people, and earn enough to buy the house. It passes
## time, opens the right panel for what the player does, and saves each morning, after a rest
## and on leaving. The rules are in TownSession.

const MAIN_MENU_SCENE := "res://menus/main_menu.tscn"
## Game minutes that pass each second
const WALKING_SPEED := 10.0
const ENCHANTING_SPEED := 0.5
const INTRO := (
	"You have a bag, a little gold and two enchantments. People around Hollowmere need things:"
	+ " some want an item enchanted, some just want it brought to them. Earn 1,000 gold and buy"
	+ " the house in town.\n\nClick the map to walk there. Click somebody with a “!” to hear what"
	+ " they need."
)

@export var town: TownDefinition

var session: TownSession
## Off in tests, so they don't touch the player's save
var saves_progress := true

var _map: TownMap
var _cursor: TownCursor
var _sidebar: TownSidebar
var _shade: ColorRect
var _place_panel: PlacePanel
var _request_panel: RequestPanel
var _rest_panel: RestPanel
var _notice: TownNotice
var _enchanting: EnchantingScreen
var _open_panel: Control
## What the player is walking to, or null
var _going_to: Resource
var _enchanted_item: CarriedGoods
var _refresh_queued := false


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
	session.travel.walk_ended.connect(_on_walk_ended)
	session.travel.ran_out_of_energy.connect(_on_rest_wanted)
	_cursor.session = session
	_map.show_session(session)
	_sidebar.show_session(session)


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
		_sidebar.refresh_bars()
	elif not _refresh_queued:
		_refresh_queued = true
		_refresh.call_deferred()


func _refresh() -> void:
	_refresh_queued = false
	_sidebar.refresh()
	if _open_panel == _place_panel:
		_place_panel.refresh()
		if session.has_house() and session.run.minutes == session.run.house_bought_at:
			_show_win()
	elif _open_panel == _request_panel:
		_request_panel.refresh()


func _on_announced(text: String) -> void:
	_sidebar.tell(text)
	_sidebar.refresh.call_deferred()


func _save() -> void:
	if saves_progress:
		TownSaves.write(session.run)


# Walking


func _go_to(thing: Resource) -> void:
	_going_to = thing
	_walk_to(spot_of(thing))


func _on_picked_ground(point: Vector2) -> void:
	_going_to = null
	_walk_to(point)


func _walk_to(point: Vector2) -> void:
	if session.is_at(point) and _going_to != null:
		session.travel.stop_walking()
		_on_walk_ended()
		return
	var route := session.travel.plan_route(point)
	if route == null:
		_sidebar.tell("There’s no way to walk there.")
	elif session.run.energy < 1.0:
		_on_rest_wanted()
	else:
		session.travel.start_walking(route)


func _on_walk_ended() -> void:
	var thing := _going_to
	_going_to = null
	if thing is PlaceDefinition:
		_open(_place_panel)
		_place_panel.open(session, thing)
	elif thing is TownRequest and (thing as TownRequest).is_open():
		_open(_request_panel)
		_request_panel.open(session, thing)
	_queue_refresh()


func _on_stopped() -> void:
	_going_to = null
	session.travel.stop_walking()


func _on_morning() -> void:
	_sidebar.tell("It’s the morning of day %d. There are fresh goods." % session.day())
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
	_go_to(request)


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
		session.run.bag.reagents(),
		session.run.designs
	)


## What people who asked for this kind of item want on it
func _brief_for(carried: CarriedGoods) -> String:
	var out: PackedStringArray = []
	for request in session.run.requests:
		var definition := request.definition
		var is_wanted := definition.goods == carried.goods and definition.wish != null
		if request.state == TownRequest.State.TAKEN and is_wanted:
			out.append("%s wants %s" % [definition.person.display_name, definition.wish.describe()])
	return ". ".join(out) + "." if not out.is_empty() else ""


func _on_enchanted(design: EnchantingDesign) -> void:
	_close_enchanting()
	session.enchant(_enchanted_item, design)
	_sidebar.tell("You made this: %s." % _enchanted_item.describe().to_lower())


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
	var columns := HBoxContainer.new()
	columns.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	columns.mouse_filter = Control.MOUSE_FILTER_IGNORE
	columns.add_theme_constant_override("separation", 0)
	add_child(columns)
	_map = TownMap.new()
	# As tall as the screen, and as wide as the picture then is
	_map.custom_minimum_size.x = 1260
	_map.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map.size_flags_stretch_ratio = 2.0
	columns.add_child(_map)
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.add_child(margin)
	_sidebar = TownSidebar.new()
	margin.add_child(_sidebar)
	_shade = ColorRect.new()
	_shade.color = Color(CandlelitStyles.NIGHT, 0.6)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.hide()
	_map.add_child(_shade)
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
	_enchanting = EnchantingScreen.new()
	add_child(_enchanting)
	_enchanting.hide()
	_cursor = TownCursor.new(_map)
	add_child(_cursor)
	_cursor.picked_thing.connect(_go_to)
	_cursor.picked_ground.connect(_on_picked_ground)
	_cursor.stopped.connect(_on_stopped)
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
