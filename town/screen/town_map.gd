class_name TownMap
extends Control

## Shows the town from above: places, people asking for something, the player, and the way being
## walked or considered. TownCursor tells it what is being pointed at.

const PERSON_RADIUS := 25.0
const PLAYER_RADIUS := 29.0
## Squares of the grid shown while planning a walk, as minutes of walking on a road
const GRID_MINUTES := 15.0
const GRID_COLOUR := Color(0.2, 0.12, 0.06, 0.45)
const NIGHT_COLOUR := Color(0.16, 0.14, 0.42, 0.5)
## How close to a thing counts as pointing at it, in map units
const POINTING := 42.0
const TIP_OFFSET := Vector2(18, 22)

var session: TownSession
## What is being pointed at: a TownRequest, a PlaceDefinition or null
var hovered: Resource
## The walk being considered, or null
var planned: TownRoute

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
	forget_plan()


func _process(_delta: float) -> void:
	if session != null and is_visible_in_tree():
		queue_redraw()


func zoom() -> float:
	return minf(size.x / session.town.terrain.size.x, size.y / session.town.terrain.size.y)


func to_screen(point: Vector2) -> Vector2:
	return point * zoom()


## The map point under a position on the whole screen
func map_point(screen_position: Vector2) -> Vector2:
	return (get_global_transform().affine_inverse() * screen_position) / zoom()


func contains(point: Vector2) -> bool:
	return Rect2(Vector2.ZERO, session.town.terrain.size).has_point(point)


## The person or place at a map point, or null. People stand above their spot, on a pin.
func thing_at(point: Vector2) -> Resource:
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


## Shows a walk being considered, with how long it takes
func consider(thing: Resource, route: TownRoute, screen_position: Vector2, hint: String) -> void:
	hovered = thing
	planned = route
	_hint_text.text = hint
	_hint.visible = not hint.is_empty()
	_hint.reset_size()
	var at := screen_position - global_position + TIP_OFFSET
	_hint.position = at.min(size - _hint.size - Vector2(8, 8))


func forget_plan() -> void:
	hovered = null
	planned = null
	_hint.hide()


func _draw() -> void:
	if session == null:
		return
	draw_texture_rect(
		session.town.map, Rect2(Vector2.ZERO, to_screen(session.town.terrain.size)), false
	)
	for patch in session.town.patches:
		if patch.until_finished not in session.run.finished:
			draw_texture_rect(
				patch.texture,
				Rect2(to_screen(patch.area.position), to_screen(patch.area.size)),
				false
			)
	_draw_night()
	if planned != null:
		_draw_grid()
	for place in session.town.places:
		var at := to_screen(place.position)
		draw_circle(at, 8.0, CandlelitStyles.INK, true, -1.0, true)
		draw_circle(at, 5.0, CandlelitStyles.BRIGHT_GOLD, true, -1.0, true)
		MapPainter.label(self, at + Vector2(0, 30), place.display_name, hovered == place)
	if planned != null:
		_draw_route(planned.points, planned, 0.0)
	elif session.travel.is_walking():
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
	var inside := Rect2(Vector2.ZERO, to_screen(session.town.terrain.size)).grow(-62.0 * zoom())
	var from := to_screen(session.run.position)
	var x := inside.position.x + fposmod(from.x - inside.position.x, step)
	while x < inside.end.x:
		draw_line(Vector2(x, inside.position.y), Vector2(x, inside.end.y), GRID_COLOUR, 1.5)
		x += step
	var y := inside.position.y + fposmod(from.y - inside.position.y, step)
	while y < inside.end.y:
		draw_line(Vector2(inside.position.x, y), Vector2(inside.end.x, y), GRID_COLOUR, 1.5)
		y += step


func _draw_night() -> void:
	var colour := NIGHT_COLOUR
	colour.a *= TownClock.darkness(session.run.minutes)
	draw_rect(Rect2(Vector2.ZERO, to_screen(session.town.terrain.size)), colour)
