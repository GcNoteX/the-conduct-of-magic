@tool
class_name StoryMapBoard
extends Control

## The real map, as it looks after any set of marks. Everything on it can be clicked and dragged,
## pictures can be made larger by their corners, and ground nobody can walk on shows while
## something is moved.

signal picked(thing: Resource)
## The writer put something somewhere: `value` is a place, or an area for a picture
signal moved(thing: Resource, property: StringName, value: Variant)

const PIN := 24.0
const HANDLE := 9.0
const SMALLEST_PICTURE := 24.0
const MOST_ZOOM := 4.0
const ZOOM_STEP := 1.15
## How far the mouse goes before a click becomes a drag, in pixels
const DRAG_START := 5.0
const BLOCKED := Color(0.75, 0.12, 0.08, 0.32)
const LABEL_DROP := 24.0

var desk: StoryDesk
## The marks the map is shown after
var finished: Array[StringName] = []
var selected: Resource
## Whether the next click puts the selected thing there
var is_placing := false:
	set(value):
		is_placing = value
		mouse_default_cursor_shape = CURSOR_CROSS if value else CURSOR_ARROW
		queue_redraw()

var _zoom := 0.0
var _corner := Vector2.ZERO
var _pressed_at := Vector2.INF
## What is being dragged, or null while dragging the map itself
var _held: Resource
## Which corner of a picture is held, or -1 for all of it
var _held_corner := -1
var _is_dragging := false
## Where the held thing would go: a Vector2, or a Rect2 for a picture
var _held_value: Variant
var _mouse := Vector2.ZERO


func _ready() -> void:
	clip_contents = true
	focus_mode = Control.FOCUS_CLICK
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	resized.connect(_keep_inside)


func show_all() -> void:
	_zoom = 0.0
	_keep_inside()


## Brings something into the middle, close enough to see
func look_at_thing(thing: Resource) -> void:
	_zoom = maxf(_zoom, _least_zoom() * 1.6)
	_corner = _middle_of(thing) - size / 2.0 / _zoom
	_keep_inside()


func to_screen(point: Vector2) -> Vector2:
	return (point - _corner) * _zoom


func to_map(at: Vector2) -> Vector2:
	return at / _zoom + _corner


func middle() -> Vector2:
	return to_map(size / 2.0)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_mouse = event.position
		_on_mouse_moved(event)
	elif event is InputEventMouseButton:
		_on_button(event)
	elif event is InputEventKey and event.pressed:
		_on_key(event)
	elif event is InputEventPanGesture:
		_corner += event.delta * 20.0 / _zoom
		_keep_inside()


func _on_button(event: InputEventMouseButton) -> void:
	match event.button_index:
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN:
			if event.pressed:
				var is_in := event.button_index == MOUSE_BUTTON_WHEEL_UP
				_zoom_at(event.position, ZOOM_STEP if is_in else 1.0 / ZOOM_STEP)
				accept_event()
		MOUSE_BUTTON_LEFT:
			if event.pressed:
				_press(event.position)
			else:
				_let_go(event.position)
		MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT:
			_held = null
			_held_value = null
			_pressed_at = event.position if event.pressed else Vector2.INF
			_is_dragging = event.pressed


func _press(at: Vector2) -> void:
	_pressed_at = at
	_is_dragging = false
	_held_value = null
	_held_corner = -1
	_held = null
	if is_placing:
		return
	if selected is MapPatch:
		_held_corner = _corner_at(at)
	_held = selected if _held_corner >= 0 else thing_at(at)


func _on_mouse_moved(event: InputEventMouseMotion) -> void:
	if not _pressed_at.is_finite():
		queue_redraw()
		return
	if not _is_dragging and event.position.distance_to(_pressed_at) > DRAG_START:
		_is_dragging = true
		if _held != null and _held != selected:
			picked.emit(_held)
	if not _is_dragging:
		return
	if _held == null:
		_corner -= event.relative / _zoom
		_keep_inside()
	else:
		_hold_at(to_map(event.position), event.shift_pressed)
	queue_redraw()


func _let_go(at: Vector2) -> void:
	if not _pressed_at.is_finite():
		return
	_pressed_at = Vector2.INF
	if is_placing and not _is_dragging:
		is_placing = false
		_hold(selected, to_map(at))
		moved.emit(selected, _property_of(selected), _held_value)
	elif _is_dragging and _held != null:
		moved.emit(_held, _property_of(_held), _held_value)
	elif not _is_dragging:
		picked.emit(_held)
	_held_value = null
	_held = null
	_is_dragging = false
	queue_redraw()


func _on_key(event: InputEventKey) -> void:
	if event.keycode == KEY_ESCAPE and is_placing:
		is_placing = false
		accept_event()
		return
	var ways: Dictionary[Key, Vector2] = {
		KEY_LEFT: Vector2.LEFT, KEY_RIGHT: Vector2.RIGHT, KEY_UP: Vector2.UP, KEY_DOWN: Vector2.DOWN
	}
	if selected == null or not ways.has(event.keycode):
		return
	var by := ways[event.keycode] * (10.0 if event.shift_pressed else 1.0)
	if selected is MapPatch:
		moved.emit(selected, &"area", Rect2(selected.area.position + by, selected.area.size))
	else:
		moved.emit(selected, &"position", selected.position + by)
	accept_event()


## The thing under the mouse: people first, then pictures, the one on top before others
func thing_at(at: Vector2) -> Resource:
	var point := to_map(at)
	var best: Resource = null
	var nearest := PIN * 1.3
	for spot in desk.world().spots():
		if not spot.is_there(finished) and spot != selected:
			continue
		var centre := to_screen(spot.position)
		if spot is QuestDefinition:
			centre.y -= PIN * 1.55
		if centre.distance_to(at) < nearest:
			nearest = centre.distance_to(at)
			best = spot
	if best != null:
		return best
	var patches := desk.world().town.patches
	for i in range(patches.size() - 1, -1, -1):
		if patches[i].area.has_point(point):
			if patches[i].is_shown(finished) or patches[i] == selected:
				return patches[i]
	return null


func _hold_at(point: Vector2, is_free: bool) -> void:
	if _held_corner >= 0:
		_held_value = _resized(_held as MapPatch, _held_corner, point, is_free)
		return
	var start := to_map(_pressed_at)
	if _held is MapPatch:
		_held_value = Rect2((_held.area.position + point - start).round(), _held.area.size)
	else:
		_held_value = (_held.position + point - start).round()


func _hold(thing: Resource, point: Vector2) -> void:
	_held = thing
	if thing is MapPatch:
		_held_value = Rect2((point - thing.area.size / 2.0).round(), thing.area.size)
	else:
		_held_value = point.round()


## A picture with one corner somewhere else. It keeps its proportions unless `is_free`.
func _resized(patch: MapPatch, corner: int, point: Vector2, is_free: bool) -> Rect2:
	var fixed := _corners(patch.area)[(corner + 2) % 4]
	var new_size := (point - fixed).abs().max(Vector2.ONE * SMALLEST_PICTURE)
	if not is_free and patch.texture != null:
		var real := patch.texture.get_size()
		new_size = real * maxf(new_size.x / real.x, new_size.y / real.y)
	var is_left := corner == 0 or corner == 3
	var is_top := corner < 2
	var start := fixed - Vector2(new_size.x if is_left else 0.0, new_size.y if is_top else 0.0)
	return Rect2(start.round(), new_size.round())


## Corners in order around: top left, top right, bottom right, bottom left
func _corners(area: Rect2) -> PackedVector2Array:
	return [
		area.position,
		Vector2(area.end.x, area.position.y),
		area.end,
		Vector2(area.position.x, area.end.y)
	]


func _corner_at(at: Vector2) -> int:
	var corners := _corners((selected as MapPatch).area)
	for i in 4:
		if to_screen(corners[i]).distance_to(at) < HANDLE * 1.6:
			return i
	return -1


func _property_of(thing: Resource) -> StringName:
	return &"area" if thing is MapPatch else &"position"


func _middle_of(thing: Resource) -> Vector2:
	if thing is MapPatch:
		return thing.area.get_center()
	if thing is TerrainArea:
		return thing.points[thing.points.size() / 2] if not thing.points.is_empty() else middle()
	return thing.position


func _least_zoom() -> float:
	var town := desk.world().town.terrain.size
	return minf(size.x / town.x, size.y / town.y)


func _zoom_at(at: Vector2, by: float) -> void:
	var point := to_map(at)
	_zoom = clampf(_zoom * by, _least_zoom(), MOST_ZOOM)
	_corner = point - at / _zoom
	_keep_inside()


func _keep_inside() -> void:
	if desk == null or size.x < 1.0 or size.y < 1.0:
		return
	_zoom = clampf(_zoom, _least_zoom(), MOST_ZOOM)
	var town := desk.world().town.terrain.size
	var seen := size / _zoom
	for axis in 2:
		if seen[axis] >= town[axis]:
			_corner[axis] = (town[axis] - seen[axis]) / 2.0
		else:
			_corner[axis] = clampf(_corner[axis], 0.0, town[axis] - seen[axis])
	queue_redraw()


func _draw() -> void:
	if desk == null or _zoom <= 0.0:
		return
	var town := desk.world().town
	draw_texture_rect(town.map, Rect2(to_screen(Vector2.ZERO), town.terrain.size * _zoom), false)
	for patch in town.patches:
		_draw_patch(patch)
	var is_moving_spot := is_placing and selected is MapSpot
	if is_moving_spot or (_is_dragging and _held is MapSpot):
		_draw_blocked()
	if selected is TerrainArea:
		_draw_ground(selected)
	var spots := desk.world().spots().filter(
		func(s: MapSpot) -> bool: return s.is_there(finished) or s == selected
	)
	spots.sort_custom(func(a: MapSpot, b: MapSpot) -> bool: return a.position.y < b.position.y)
	for spot: MapSpot in spots:
		_draw_spot(spot)
	if selected is MapPatch:
		_draw_frame(selected)
	if is_placing:
		MapPainter.flag(self, _mouse, CandlelitStyles.BRIGHT_GOLD)


func _draw_patch(patch: MapPatch) -> void:
	if patch.texture == null:
		return
	var is_shown := patch.is_shown(finished)
	if not is_shown and patch != selected:
		return
	var area := _area_of(patch)
	var colour := Color.WHITE if is_shown else Color(Color.WHITE, 0.45)
	draw_texture_rect(
		patch.texture, Rect2(to_screen(area.position), area.size * _zoom), false, colour
	)


func _area_of(patch: MapPatch) -> Rect2:
	return _held_value if _held == patch and _held_value is Rect2 else patch.area


func _draw_frame(patch: MapPatch) -> void:
	var area := _area_of(patch)
	var box := Rect2(to_screen(area.position), area.size * _zoom)
	draw_rect(box, CandlelitStyles.INK, false, 4.0)
	draw_rect(box, CandlelitStyles.BRIGHT_GOLD, false, 2.0)
	for corner in _corners(box):
		draw_circle(corner, HANDLE, CandlelitStyles.INK, true, -1.0, true)
		draw_circle(corner, HANDLE - 2.5, CandlelitStyles.BRIGHT_GOLD, true, -1.0, true)


func _draw_spot(spot: MapSpot) -> void:
	var place := spot.position
	if _held == spot and _held_value is Vector2:
		place = _held_value
	var at := to_screen(place)
	var is_lit := spot == selected
	var title := StoryWorld.title_of(spot)
	if spot is QuestDefinition:
		var edge := CandlelitStyles.BRIGHT_GOLD if is_lit else CandlelitStyles.GOLD
		if spot.is_draft:
			edge = CandlelitStyles.PARCHMENT
		if spot.person != null and spot.person.face != null:
			MapPainter.pin(self, at, PIN, spot.person.face, edge)
		else:
			draw_circle(at - Vector2(0, PIN * 1.55), PIN, edge, true, -1.0, true)
			MapPainter.badge(self, at - Vector2(0, PIN * 1.55), "?", CandlelitStyles.WARNING)
	else:
		var colour := TownMap.STALL_COLOUR if spot is StallSpot else CandlelitStyles.BRIGHT_GOLD
		draw_circle(at, 8.0, CandlelitStyles.INK, true, -1.0, true)
		draw_circle(at, 5.5, colour, true, -1.0, true)
	if is_lit or _zoom > _least_zoom() * 1.5 or _is_near(at):
		MapPainter.label(self, at + Vector2(0, LABEL_DROP), title, is_lit)


func _is_near(at: Vector2) -> bool:
	return at.distance_to(_mouse) < PIN * 2.0


## Everywhere nobody can stand
func _draw_blocked() -> void:
	var terrain := desk.world().town.terrain
	var paths := desk.checker.reach.paths_after(finished)
	var cells := Vector2i((terrain.size / terrain.cell).ceil())
	for x in cells.x:
		for y in cells.y:
			var corner := Vector2(x, y) * terrain.cell
			if not paths.can_stand(corner + Vector2.ONE * terrain.cell / 2.0):
				draw_rect(Rect2(to_screen(corner), Vector2.ONE * terrain.cell * _zoom), BLOCKED)


func _draw_ground(area: TerrainArea) -> void:
	var points: PackedVector2Array = []
	for point in area.points:
		points.append(to_screen(point))
	if area.shape == TerrainArea.Shape.PATCH and points.size() > 2:
		points.append(points[0])
	if points.size() > 1:
		var width := area.width * _zoom if area.shape == TerrainArea.Shape.STRIP else 4.0
		draw_polyline(points, Color(CandlelitStyles.BRIGHT_GOLD, 0.6), width, true)
