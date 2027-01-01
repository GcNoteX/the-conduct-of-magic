class_name TownCursor
extends Node

## The mouse on the town map. It decides what is being pointed at and what a click means; the map
## only shows it.

signal picked_thing(thing: Resource)
signal picked_ground(point: Vector2)
signal stopped

const HINT_COST := "%s, %d energy"
const HINT_TIRED := "%s\nToo far without a rest"
const HINT_BLOCKED := "You can’t walk there"

var session: TownSession
## Off while a panel is open
var enabled := true:
	set(value):
		enabled = value
		if not enabled:
			_map.forget_plan()

var _map: TownMap


func _init(map: TownMap) -> void:
	_map = map


func _unhandled_input(event: InputEvent) -> void:
	if not enabled or session == null or event is not InputEventMouse:
		return
	var mouse: InputEventMouse = event
	var point := _map.map_point(mouse.position)
	if not _map.contains(point):
		_map.forget_plan()
		return
	var thing := _map.thing_at(point)
	if event is InputEventMouseMotion:
		_point_at(thing, point, mouse.position)
		return
	var button := event as InputEventMouseButton
	if button == null or not button.pressed:
		return
	if button.button_index == MOUSE_BUTTON_RIGHT:
		stopped.emit()
	elif button.button_index == MOUSE_BUTTON_LEFT:
		_map.forget_plan()
		if thing != null:
			picked_thing.emit(thing)
		elif session.travel.can_reach(point):
			picked_ground.emit(point)


func _point_at(thing: Resource, point: Vector2, screen_position: Vector2) -> void:
	var to := TownScreen.spot_of(thing) if thing != null else point
	var title := _title_of(thing)
	if session.is_at(to):
		_map.consider(thing, null, screen_position, title)
		return
	var route := session.travel.plan_route(to)
	if route == null:
		_map.consider(thing, null, screen_position, HINT_BLOCKED)
		return
	var minutes := route.total_minutes()
	var hint := (
		HINT_COST % [TownClock.span_text(minutes), ceili(session.travel.energy_for(minutes))]
	)
	if minutes > session.travel.walking_left():
		hint = HINT_TIRED % hint
	if not title.is_empty():
		hint = title + "\n" + hint
	_map.consider(thing, route, screen_position, hint)


func _title_of(thing: Resource) -> String:
	if thing is PlaceDefinition:
		return (thing as PlaceDefinition).display_name
	if thing is TownRequest:
		var request: TownRequest = thing
		if request.state == TownRequest.State.ASKING:
			return "%s needs something" % request.definition.person.display_name
		return "%s: %s" % [request.definition.person.display_name, request.definition.describe()]
	return ""
