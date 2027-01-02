class_name TownCursor
extends Node

## The mouse on the town map, and the keys for the map itself (the other keys are in
## TownHotkeys). It decides what is being pointed at and what a click means; the map
## only shows it.

signal picked_thing(thing: MapSpot)
signal picked_ground(point: Vector2)
signal stopped
## The key that opens and closes the sidebar
signal wants_sidebar
## The key that shows and hides the grid
signal wants_grid
## The key, to see the whole town or go back to where the view was
signal wants_whole(is_whole: bool)
## The wheel, to go some steps further out, or closer if `steps` is negative
signal wants_zoom(steps: int, at: Vector2)

const SIDEBAR_KEY := KEY_TAB
const GRID_KEY := KEY_G
const WHOLE_KEY := KEY_M
const HINT_COST := "%s\n%s, %d energy"
const HINT_TIRED := "\nToo far without a rest"
const HINT_BLOCKED := "%s\nYou can’t walk there yet"
## How far the mouse moves with the button down before it's a drag and not a click
const DRAG_DISTANCE := 8.0

var session: TownSession
## Off while a panel is open
var enabled := true:
	set(value):
		enabled = value
		if not enabled:
			_is_pressed = false
			_map.point_at(null, "")

var _map: TownMap
var _is_pressed := false
var _is_dragging := false
## Where the mouse was last, on the screen
var _mouse_at := Vector2.INF
## After a click nothing is pointed at until the mouse moves, so hints don't follow a walk
var _has_picked := false
var _pressed_at := Vector2.ZERO


func _init(map: TownMap) -> void:
	_map = map


func _notification(what: int) -> void:
	# A button let go of meanwhile never says so, and the map would stick to the mouse
	if what == NOTIFICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_is_pressed = false
		_is_dragging = false


## The map can move under a mouse that stays still, so what is under it is looked up again
func _process(_delta: float) -> void:
	if not enabled or session == null or _is_dragging or _has_picked:
		return
	var is_over_button := get_viewport().gui_get_hovered_control() != null
	_look_at(null if is_over_button else _thing_under(_mouse_at))


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if enabled and key != null and key.pressed and not key.echo:
		if key.keycode == SIDEBAR_KEY:
			wants_sidebar.emit()
		elif key.keycode == GRID_KEY:
			wants_grid.emit()
		elif key.keycode == WHOLE_KEY:
			wants_whole.emit(not _map.shows_whole)
	if not enabled or session == null or event is not InputEventMouse:
		return
	var mouse: InputEventMouse = event
	var point := _map.map_point(mouse.position)
	if event is InputEventMouseMotion:
		_on_moved(event)
		return
	var button := event as InputEventMouseButton
	if button.button_index == MOUSE_BUTTON_RIGHT and button.pressed:
		stopped.emit()
	elif button.button_index == MOUSE_BUTTON_WHEEL_DOWN and button.pressed:
		wants_zoom.emit(1, mouse.position)
	elif button.button_index == MOUSE_BUTTON_WHEEL_UP and button.pressed:
		wants_zoom.emit(-1, mouse.position)
	elif button.button_index == MOUSE_BUTTON_LEFT and button.pressed:
		_is_pressed = _map.contains(point)
		_is_dragging = false
		_pressed_at = mouse.position
	elif button.button_index == MOUSE_BUTTON_LEFT and _is_pressed:
		_is_pressed = false
		if not _is_dragging:
			_pick(point)
		_is_dragging = false


func _on_moved(motion: InputEventMouseMotion) -> void:
	if _is_pressed and motion.position.distance_to(_pressed_at) > DRAG_DISTANCE:
		_is_dragging = true
	if _is_pressed and _is_dragging:
		_map.point_at(null, "")
		_map.pan(motion.relative)
		return
	_has_picked = false
	_mouse_at = motion.position
	_look_at(_thing_under(_mouse_at))


func _thing_under(screen_position: Vector2) -> MapSpot:
	var point := _map.map_point(screen_position)
	return _map.thing_at(point) if _map.contains(point) else null


func _look_at(thing: MapSpot) -> void:
	if thing != _map.hovered:
		_map.point_at(thing, _hint_for(thing))


func _pick(point: Vector2) -> void:
	var thing := _map.thing_at(point)
	_has_picked = true
	_map.point_at(null, "")
	if thing != null:
		picked_thing.emit(thing)
	else:
		picked_ground.emit(point)


func _hint_for(thing: MapSpot) -> String:
	if thing == null:
		return ""
	var title := _title_of(thing)
	var to := thing.position
	if session.is_at(to):
		# The map already says what a click does
		return ""
	var route := session.route_to(thing)
	if route == null:
		return HINT_BLOCKED % title
	var minutes := route.total_minutes()
	var cost := ceili(session.travel.energy_for(minutes))
	var hint := HINT_COST % [title, TownClock.span_text(minutes), cost]
	if minutes > session.travel.walking_left():
		hint += HINT_TIRED
	return hint


func _title_of(thing: MapSpot) -> String:
	if thing is not QuestDefinition:
		return session.run.name_of(thing)
	var quest: QuestDefinition = thing
	if not session.quests.has_met(quest):
		return "%s looks troubled" % quest.person.display_name
	return "%s: %s" % [quest.person.display_name, quest.title]
