class_name TownMap
extends Control

## Shows the town from above: places, people asking for something, the player, and the way being
## walked. It always fills the space it has, and follows the player when that only fits part of
## the town. TownCursor tells it what is being pointed at and when it's dragged.

const PERSON_RADIUS := 25.0
const PLAYER_RADIUS := 29.0
## Squares of the grid, as minutes of walking on a road
const GRID_MINUTES := 15.0
const GRID_COLOUR := Color(0.2, 0.12, 0.06, 0.45)
const NIGHT_COLOUR := Color(0.16, 0.14, 0.42, 0.5)
## How close to a thing counts as pointing at it, in map units
const POINTING := 42.0
## How quickly the view catches up with the player
const FOLLOWING := 4.0
const HINT_GAP := 12.0
## Shown under whatever a click would open
const TALK := "Click to talk"
const GO_IN := "Click to go in"
const PROMPT_DROP := 26.0
## How far under its dot a place has its name
const LABEL_DROP := 30.0

var session: TownSession
## What is being pointed at: a TownRequest, a PlaceDefinition or null
var hovered: Resource
var shows_grid := false

## The labels on the screen, which can be clicked too: what each is for, and where it is
var _labels: Array[Array] = []
## The map point in the middle of the view
var _looking_at := Vector2.ZERO
var _hint: PanelContainer
var _hint_text: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_hint = PanelContainer.new()
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.hide()
	add_child(_hint)
	_hint_text = Label.new()
	_hint.add_child(_hint_text)


func show_session(new_session: TownSession) -> void:
	session = new_session
	_looking_at = session.run.position
	point_at(null, "")


func _process(delta: float) -> void:
	if session != null and is_visible_in_tree():
		if session.travel.is_walking():
			_looking_at = _looking_at.lerp(session.run.position, 1.0 - exp(-FOLLOWING * delta))
		_place_hint()
		queue_redraw()


func zoom() -> float:
	return maxf(size.x / session.town.terrain.size.x, size.y / session.town.terrain.size.y)


func to_screen(point: Vector2) -> Vector2:
	return (point - _view_middle()) * zoom() + size / 2.0


## The map point under a position on the whole screen
func map_point(screen_position: Vector2) -> Vector2:
	var here := get_global_transform().affine_inverse() * screen_position
	return (here - size / 2.0) / zoom() + _view_middle()


## Moves the view by a distance on the screen
func pan(by: Vector2) -> void:
	_looking_at = _view_middle() - by / zoom()


func contains(point: Vector2) -> bool:
	return Rect2(Vector2.ZERO, session.town.terrain.size).has_point(point)


## The person or place at a map point, or null. People stand above their spot, on a pin.
func thing_at(point: Vector2) -> Resource:
	for i in range(_labels.size() - 1, -1, -1):
		var box: Rect2 = _labels[i][1]
		if box.has_point(to_screen(point)):
			return _labels[i][0]
	var best: Resource = null
	var nearest := POINTING
	for request in session.run.requests:
		var face := request.definition.position - Vector2(0, PERSON_RADIUS * 1.5 / zoom())
		var gap := point.distance_to(face)
		if gap < nearest:
			nearest = gap
			best = request
	if best != null:
		return best
	for place in session.town.places:
		var gap := minf(
			point.distance_to(place.position),
			point.distance_to(place.position + Vector2(0, 32.0 / zoom()))
		)
		if gap < nearest:
			nearest = gap
			best = place
	return best


## Marks a place or person and says something about it, or nothing if `thing` is null
func point_at(thing: Resource, hint: String) -> void:
	hovered = thing
	_hint_text.text = hint
	_hint.visible = not hint.is_empty()
	_hint.reset_size()
	if thing != null:
		_place_hint()


## Keeps the hint just under what it's about
func _place_hint() -> void:
	if hovered is TownRequest and not (hovered as TownRequest).is_open():
		point_at(null, "")
	if hovered == null:
		return
	var at := to_screen(TownScreen.spot_of(hovered)) + Vector2(-_hint.size.x / 2.0, HINT_GAP)
	if hovered is PlaceDefinition:
		at.y += LABEL_DROP + HINT_GAP
	_hint.position = at.clamp(Vector2.ZERO, (size - _hint.size).max(Vector2.ZERO))


## The middle of the view, kept far enough from the edges that only the map shows
func _view_middle() -> Vector2:
	var half := size / 2.0 / zoom()
	return _looking_at.clamp(half, (session.town.terrain.size - half).max(half))


func _map_rect() -> Rect2:
	return Rect2(to_screen(Vector2.ZERO), session.town.terrain.size * zoom())


func _draw() -> void:
	if session == null:
		return
	_labels.clear()
	draw_texture_rect(session.town.map, _map_rect(), false)
	for patch in session.town.patches:
		if patch.until_finished not in session.run.finished:
			draw_texture_rect(
				patch.texture,
				Rect2(to_screen(patch.area.position), patch.area.size * zoom()),
				false
			)
	_draw_night()
	if shows_grid:
		_draw_grid()
	for place in session.town.places:
		var at := to_screen(place.position)
		draw_circle(at, 8.0, CandlelitStyles.INK, true, -1.0, true)
		draw_circle(at, 5.0, CandlelitStyles.BRIGHT_GOLD, true, -1.0, true)
		_draw_label(place, at + Vector2(0, LABEL_DROP), place.display_name, hovered == place)
		if _shows_prompt(place):
			_draw_label(place, at + Vector2(0, LABEL_DROP * 2.1), GO_IN, true)
	if session.travel.is_walking():
		_draw_route(
			session.travel.route.ahead(session.travel.walked),
			session.travel.route,
			session.travel.walked
		)
	_draw_people()


func _draw_people() -> void:
	# Further down the map is nearer, so it goes on top
	var requests := session.run.requests.duplicate()
	requests.sort_custom(
		func(a: TownRequest, b: TownRequest) -> bool:
			return a.definition.position.y < b.definition.position.y
	)
	var is_beside_someone := false
	for request: TownRequest in requests:
		var person := request.definition.person
		var spot := request.definition.position
		is_beside_someone = is_beside_someone or session.is_at(spot)
		var edge := CandlelitStyles.BRIGHT_GOLD if hovered == request else CandlelitStyles.PARCHMENT
		var centre := MapPainter.pin(self, to_screen(spot), PERSON_RADIUS, person.face, edge)
		if _shows_prompt(request):
			_draw_label(request, to_screen(spot) + Vector2(0, PROMPT_DROP), TALK, true)
		var corner := centre + Vector2(PERSON_RADIUS, -PERSON_RADIUS) * 0.8
		if request.has_deadline():
			MapPainter.clock_ring(
				self, centre, PERSON_RADIUS, request.time_left(session.run.minutes)
			)
		if request.state == TownRequest.State.ASKING:
			MapPainter.badge(self, corner, "!", CandlelitStyles.BRIGHT_GOLD)
		elif not session.requests.answers_to(request).is_empty():
			MapPainter.badge(self, corner, "✓", CandlelitStyles.READY)
	var at := to_screen(session.run.position)
	if is_beside_someone:
		at += Vector2(-PLAYER_RADIUS * 1.7, 6.0)
	MapPainter.pin(self, at, PLAYER_RADIUS, session.town.player_face, CandlelitStyles.GOLD)


func _shows_prompt(thing: Resource) -> bool:
	return not session.travel.is_walking() and session.is_at(TownScreen.spot_of(thing))


func _draw_label(thing: Resource, at: Vector2, text: String, lit: bool) -> void:
	_labels.append([thing, MapPainter.label(self, at, text, lit)])


## The way ahead, with the part the player is too tired for in another colour
func _draw_route(points: PackedVector2Array, whole: TownRoute, walked: float) -> void:
	var limit := walked + session.travel.walking_left()
	var near: PackedVector2Array = []
	var far: PackedVector2Array = []
	for point in points:
		near.append(to_screen(point))
	if limit < whole.total_minutes():
		far = whole.ahead(limit)
		for i in far.size():
			far[i] = to_screen(far[i])
		near.resize(maxi(points.size() - far.size() + 1, 1))
		near.append(far[0])
		MapPainter.dashes(self, far, CandlelitStyles.WARNING)
	MapPainter.dashes(self, near, CandlelitStyles.BRIGHT_GOLD)
	var colour := CandlelitStyles.WARNING if not far.is_empty() else CandlelitStyles.BRIGHT_GOLD
	MapPainter.flag(self, to_screen(whole.end()), colour)


func _draw_grid() -> void:
	var step := GRID_MINUTES / TownPaths.ROAD_MINUTES * zoom()
	var inside := _map_rect().grow(-62.0 * zoom())
	var x := inside.position.x + step
	while x < inside.end.x:
		draw_line(Vector2(x, inside.position.y), Vector2(x, inside.end.y), GRID_COLOUR, 1.5)
		x += step
	var y := inside.position.y + step
	while y < inside.end.y:
		draw_line(Vector2(inside.position.x, y), Vector2(inside.end.x, y), GRID_COLOUR, 1.5)
		y += step


func _draw_night() -> void:
	var colour := NIGHT_COLOUR
	colour.a *= TownClock.darkness(session.run.minutes)
	draw_rect(_map_rect(), colour)
