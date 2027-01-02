class_name VillageWalker
extends VillageThing

## Somebody on the shop floor or the map, who walks around what is in the way. Things such as a
## candle can be put over their head, and they can say something.

signal arrived

const WALKING := 400.0
## Nearer than this is there already
const CLOSE := 12.0
const SPEECH_SECONDS := 2.6
const SPEECH_GAP := 10.0

## How fast they go on a road, in map units a second
var speed := WALKING
## Over their head, with its middle below at 0, 0
var above := Control.new()
## How high that reaches
var headroom := 0.0
var paths: TownPaths

var _view := VisitorView.new()
var _route: TownRoute
var _walked := 0.0
var _speech: PanelContainer
var _speech_left := 0.0


func _init(new_paths: TownPaths, by: float) -> void:
	super()
	paths = new_paths
	_view.scale = Vector2.ONE * by
	add_child(_view)
	above.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(above)


func _process(delta: float) -> void:
	if _speech_left > 0.0:
		_speech_left -= delta
		if _speech_left <= 0.0:
			hush()
	if _route == null:
		return
	var before := foot()
	_walked += delta * speed * TownPaths.ROAD_MINUTES
	stand_at(_route.at(_walked))
	var step := foot().x - before.x
	if absf(step) > 0.2:
		_view.faces_left = step < 0.0
	if _walked >= _route.total_minutes():
		stop()
		arrived.emit()


func show_look(look: VisitorLook) -> void:
	_view.show_small_look(look)
	_fit(look.body.small_drawings[0].get_width())


func show_person(person: PersonDefinition) -> void:
	_view.show_small_person(person)
	_fit(person.standing.get_width())


## Goes there, or as near as they can get. Returns whether they are on the way.
func walk_to(point: Vector2) -> bool:
	var to := paths.nearest_ground(point)
	if to.distance_to(foot()) < CLOSE:
		stop()
		arrived.emit.call_deferred()
		return false
	_route = paths.route(paths.nearest_ground(foot()), to)
	_walked = 0.0
	_view.is_walking = _route != null
	return _route != null


func stop() -> void:
	_route = null
	_view.is_walking = false


func face(is_left: bool) -> void:
	_view.faces_left = is_left


func is_walking() -> bool:
	return _route != null


## The way still to go, for showing it
func way_ahead() -> PackedVector2Array:
	return _route.ahead(_walked) if _route != null else PackedVector2Array()


## Says it for a moment, or until they say something else with INF seconds
func say(text: String, seconds: float = SPEECH_SECONDS) -> void:
	if text.is_empty():
		return
	hush()
	_speech = PanelContainer.new()
	_speech.theme_type_variation = CandlelitStyles.SLIP_PANEL
	_speech.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_speech.z_index = 5
	CandlelitStyles.add_label(_speech, CandlelitStyles.spoken(text), CandlelitStyles.INK_LABEL)
	add_child(_speech)
	_speech.reset_size()
	_speech.position = Vector2(
		(size.x - _speech.size.x) / 2.0, above.position.y - headroom - _speech.size.y - SPEECH_GAP
	)
	_speech_left = seconds
	_view.talk()


func hush() -> void:
	_speech_left = 0.0
	if is_instance_valid(_speech):
		_speech.queue_free()


## How much room they take, so they can be pointed at
func _fit(width: float) -> void:
	var at := foot()
	_view.show()
	size = Vector2(width, _view.height()) * _view.scale
	pivot_offset = Vector2(size.x / 2.0, size.y)
	_view.position = pivot_offset
	above.position = Vector2(size.x / 2.0, 0.0)
	stand_at(at)
