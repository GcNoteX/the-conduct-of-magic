class_name MapMover
extends Node

## Moves the map while an arrow key is held or the mouse is at the edge of the screen, or walks
## with the arrow keys if the player prefers that. TownCursor says when it may.

## The player would like to walk but is too tired to
signal is_too_tired

## Screen pixels the map moves each second
const PAN_SPEED := 1100.0
## How quickly the map gets up to speed, and stops
const PAN_EASING := 12.0
## How close to the edge of the screen the mouse has to be, and for how long
const EDGE := 14.0
const EDGE_SECONDS := 0.15
## How far ahead a walk with the keys is planned, in map units. Shorter steps get closer to walls.
const STRIDES: Array[float] = [36.0, 14.0, 6.0]
const KEYS: Dictionary[Key, Vector2] = {
	KEY_LEFT: Vector2.LEFT,
	KEY_RIGHT: Vector2.RIGHT,
	KEY_UP: Vector2.UP,
	KEY_DOWN: Vector2.DOWN,
	KEY_A: Vector2.LEFT,
	KEY_D: Vector2.RIGHT,
	KEY_W: Vector2.UP,
	KEY_S: Vector2.DOWN,
}

var session: TownSession

var _map: TownMap
var _cursor: TownCursor
var _held: Dictionary[Key, bool] = {}
var _panning := Vector2.ZERO
var _at_edge := 0.0
var _mouse_at := Vector2.INF
var _is_walking := false


func _init(map: TownMap, cursor: TownCursor) -> void:
	_map = map
	_cursor = cursor


func _notification(what: int) -> void:
	# A key let go of while the window is away never says so
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_PAUSED:
		_held.clear()
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_MOUSE_EXIT:
		_mouse_at = Vector2.INF


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and KEYS.has(key.keycode) and not key.pressed:
		_held.erase(key.keycode)
	elif event is InputEventMouseMotion:
		_mouse_at = (event as InputEventMouseMotion).position


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key.pressed and not key.echo and KEYS.has(key.keycode) and _cursor.enabled:
		_held[key.keycode] = true


func _process(delta: float) -> void:
	if session == null:
		return
	if not _cursor.enabled:
		_held.clear()
	var way := _held_way()
	if Settings.interface.walks_with_keys:
		_walk(way)
		way = Vector2.ZERO
	elif _is_walking:
		_walk(Vector2.ZERO)
	way += _edge_way(delta)
	if way == Vector2.ZERO and _map.is_following():
		# A walk began meanwhile, and the view goes along with it
		_panning = Vector2.ZERO
	_panning = _panning.lerp(way.limit_length() * PAN_SPEED, 1.0 - exp(-PAN_EASING * delta))
	if _panning.length() > 1.0:
		_map.pan(-_panning * delta)


## Whether the player is walking with the keys right now
func is_walking() -> bool:
	return _is_walking


func _held_way() -> Vector2:
	var out := Vector2.ZERO
	for key in _held:
		out += KEYS[key]
	return out.sign()


func _edge_way(delta: float) -> Vector2:
	var out := Vector2.ZERO
	if Settings.interface.pans_at_edges and _cursor.enabled and _mouse_at.is_finite():
		var screen := _map.get_viewport_rect().size
		out.x = float(_mouse_at.x > screen.x - EDGE) - float(_mouse_at.x < EDGE)
		out.y = float(_mouse_at.y > screen.y - EDGE) - float(_mouse_at.y < EDGE)
	_at_edge = _at_edge + delta if out != Vector2.ZERO else 0.0
	return out if _at_edge > EDGE_SECONDS else Vector2.ZERO


## Keeps a short walk going ahead of the player for as long as a key is held
func _walk(way: Vector2) -> void:
	if way == Vector2.ZERO:
		if _is_walking:
			_is_walking = false
			_map.shows_route = true
			session.travel.stop_walking()
		return
	if session.run.energy < 1.0:
		_held.clear()
		is_too_tired.emit()
		return
	var route := _way_ahead(way)
	if route == null:
		if _is_walking:
			session.travel.stop_walking()
		return
	_is_walking = true
	_map.shows_route = false
	_map.follow_player()
	session.travel.start_walking(route)


## A short way in a direction. Against a wall it slides along instead of stopping.
func _way_ahead(way: Vector2) -> TownRoute:
	var from := session.run.position
	for along: Vector2 in [way, Vector2(way.x, 0.0), Vector2(0.0, way.y)]:
		if along == Vector2.ZERO:
			continue
		for stride in STRIDES:
			var route := session.travel.paths.straight(from, from + along.normalized() * stride)
			if route != null:
				return route
	return null
