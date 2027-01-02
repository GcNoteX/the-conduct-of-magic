class_name TownMap
extends Control

## Shows the town from above: places, people with quests, stalls, the player, and the way being
## walked. Up close it shows part of the town and follows the player. It can also show the whole
## town at once, without the people. TownCursor tells it what is being pointed at and when it's
## dragged.

const PERSON_RADIUS := 32.0
const PLAYER_RADIUS := 36.0
## On the map of the whole town, so less of it is covered
const SMALL_PLAYER_RADIUS := 22.0
## Screen pixels for each map unit up close
const CLOSE_ZOOM := 2.2
## How long it takes to go between up close and the whole town
const ZOOM_SECONDS := 0.4
## Steps of the mouse wheel from up close to the whole town, and how long each takes
const ZOOM_STEPS := 4
const STEP_SECONDS := 0.2
## People fold away into the ground over the last part of the way out
const PEOPLE_FOLD := 0.78
const SMALLEST_PERSON := 6.0
## Room left around the whole town
const WHOLE_MARGIN := 24.0
## Squares of the grid, as minutes of walking on a road
const GRID_MINUTES := 2.0
const GRID_COLOUR := Color(0.2, 0.12, 0.06, 0.45)
const STALL_COLOUR := Color("e8643c")
const NIGHT_COLOUR := Color(0.16, 0.14, 0.42, 0.5)
## How close to a thing counts as pointing at it, in screen pixels
const POINTING := 50.0
## How quickly the view catches up with the player
const FOLLOWING := 4.0
## How quickly the drawn player catches up with where they are, which rounds off the corners
const STEADYING := 14.0
const HINT_GAP := 12.0
## Shown under whatever a click would open
const TALK := "Click to talk"
const GO_IN := "Click to go in"
const SET_UP := "Click to set up"
const PROMPT_DROP := 26.0
## How far under its dot a place has its name
const LABEL_DROP := 30.0
## Between names and prompts that would touch
const LABEL_GAP := 3.0

var session: TownSession
## What is being pointed at, or null
var hovered: MapSpot
var shows_grid := false
## Whether the whole town is shown, or is about to be
var shows_whole := false:
	set(value):
		shows_whole = value
		_start_zooming()
## Left out while the player walks with the keys, which has no end to show the way to
var shows_route := true
## How much of the bottom is under the small buttons
var bottom_cover := 0.0
## How much of the left and right the whole town moves aside for, as far as there is room
var side_covers := Vector2.ZERO

## The labels on the screen, which can be clicked too: what each is for, and where it is
var _labels: Array[Array] = []
## The map point in the middle of the view
var _looking_at := Vector2.ZERO
## Whether the view keeps going to the player. Dragging the map stops it until the next walk.
var _is_following := true
## Where the player is drawn
var _player_at := Vector2.ZERO
## How far out the view is, from 0 up close to 1 for the whole town
var _out := 0.0
## How far out it was before the whole town was shown, to go back to
var _out_before := 0.0
## The place on the screen that stays over the same spot while zooming, or INF
var _zoom_at := Vector2.INF
## The spot itself, on the map
var _zoom_to_spot := Vector2.ZERO
var _zooming: Tween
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
	_player_at = session.run.position
	_is_following = true
	point_at(null, "")


func _process(delta: float) -> void:
	if session != null and is_visible_in_tree():
		_player_at = _player_at.lerp(session.run.position, 1.0 - exp(-STEADYING * delta))
		if _is_following:
			_looking_at = _looking_at.lerp(_player_at, 1.0 - exp(-FOLLOWING * delta))
		_place_hint()
		queue_redraw()


func zoom() -> float:
	var town := session.town.terrain.size
	var close := maxf(CLOSE_ZOOM, maxf(size.x / town.x, size.y / town.y))
	var room := size - Vector2.ONE * WHOLE_MARGIN * 2.0
	var whole := minf(room.x / town.x, room.y / town.y)
	# Steady steps to the eye are equal ratios, not equal amounts
	return close * pow(whole / close, _out)


func to_screen(point: Vector2) -> Vector2:
	return (point - _view_middle()) * zoom() + size / 2.0


## The map point under a position on the whole screen
func map_point(screen_position: Vector2) -> Vector2:
	var here := get_global_transform().affine_inverse() * screen_position
	return (here - size / 2.0) / zoom() + _view_middle()


## Goes some steps of the wheel further out, or closer if `steps` is negative. Whatever is under
## `at`, a position on the whole screen, stays there. During a walk the player does instead.
func zoom_by(steps: int, at: Vector2) -> void:
	var from := 1.0 if shows_whole else _out_before
	var to := clampf((roundf(from * ZOOM_STEPS) + steps) / ZOOM_STEPS, 0.0, 1.0)
	if is_equal_approx(from, to):
		return
	if to >= 1.0:
		shows_whole = true
		return
	_out_before = to
	var spot_before := _zoom_at
	if shows_whole:
		shows_whole = false
		_zoom_at = spot_before
	if not session.travel.is_walking():
		var here := get_global_transform().affine_inverse() * at
		# Steps with a still mouse go for the same spot, even if the edge of the map kept it away
		if here != _zoom_at:
			_zoom_to_spot = map_point(at)
		_zoom_at = here
		_is_following = false
	_zoom_to(to, STEP_SECONDS)


## How far out the view is or is going, from 0 up close to just under 1. The whole town doesn't
## count.
func zoomed_out() -> float:
	return _out_before


## Starts at a distance, such as the one the player left the map at
func set_zoomed_out(out: float) -> void:
	_out_before = clampf(out, 0.0, 1.0 - 1.0 / ZOOM_STEPS)
	if not shows_whole:
		_out = _out_before


## Moves the view by a distance on the screen
func pan(by: Vector2) -> void:
	_is_following = false
	_zoom_at = Vector2.INF
	_looking_at = _view_middle() - by / zoom()


## Brings the view back to the player, and keeps it there
func follow_player() -> void:
	_is_following = true
	_zoom_at = Vector2.INF


func is_following() -> bool:
	return _is_following


func contains(point: Vector2) -> bool:
	return Rect2(Vector2.ZERO, session.town.terrain.size).has_point(point)


## The person or place at a map point, or null. People stand above their spot, on a pin.
func thing_at(point: Vector2) -> MapSpot:
	for i in range(_labels.size() - 1, -1, -1):
		var box: Rect2 = _labels[i][1]
		if box.has_point(to_screen(point)):
			return _labels[i][0]
	var best: MapSpot = null
	var nearest := POINTING / zoom()
	for quest in _people():
		var face := quest.position - Vector2(0, _person_radius() * 1.5 / zoom())
		var gap := point.distance_to(face)
		if gap < nearest:
			nearest = gap
			best = quest
	if best != null:
		return best
	for spot in _labelled():
		var gap := minf(
			point.distance_to(spot.position),
			point.distance_to(spot.position + Vector2(0, 32.0 / zoom()))
		)
		if gap < nearest:
			nearest = gap
			best = spot
	return best


## Marks a place or person and says something about it, or nothing if `thing` is null
func point_at(thing: MapSpot, hint: String) -> void:
	hovered = thing
	_hint_text.text = hint
	_hint.visible = not hint.is_empty()
	_hint.reset_size()
	if thing != null:
		_place_hint()


## Keeps the hint just under what it's about
func _place_hint() -> void:
	if hovered == null:
		return
	var at := to_screen(hovered.position) + Vector2(-_hint.size.x / 2.0, HINT_GAP)
	if hovered is not QuestDefinition:
		at.y += LABEL_DROP + HINT_GAP
	if at.y + _hint.size.y > size.y - bottom_cover:
		# Above it instead, clear of its face or dot
		var tall := HINT_GAP
		if hovered is QuestDefinition:
			tall = MapPainter.pin_box(Vector2.ZERO, _person_radius()).size.y
		at.y = to_screen(hovered.position).y - tall - HINT_GAP - _hint.size.y
	_hint.position = at.clamp(Vector2.ZERO, (size - _hint.size).max(Vector2.ZERO))


## The middle of the view, kept far enough from the edges that only the map shows
func _view_middle() -> Vector2:
	var half := size / 2.0 / zoom()
	var town := session.town.terrain.size
	var out := _looking_at.clamp(half, (town - half).max(half))
	for axis in 2:
		if half[axis] * 2.0 > town[axis]:
			out[axis] = town[axis] / 2.0
	var spare := maxf(half.x - town.x / 2.0, 0.0)
	out.x -= clampf((side_covers.x - side_covers.y) / 2.0 / zoom(), -spare, spare)
	return out


## The people to show: everybody up close, and nobody on the map of the whole town
func _people() -> Array[QuestDefinition]:
	var out: Array[QuestDefinition] = []
	if not shows_whole:
		out = session.quest_people()
	return out


## Everything marked by a dot and a name: places and stalls
func _labelled() -> Array[MapSpot]:
	var out: Array[MapSpot] = []
	out.append_array(session.places())
	out.append_array(session.town.stalls)
	return out


## How big the circle around a face is drawn: smaller further out, and nothing for the whole town
func _person_radius() -> float:
	var size_now := lerpf(PERSON_RADIUS, SMALL_PLAYER_RADIUS, _out)
	return size_now * (1.0 - smoothstep(PEOPLE_FOLD, 1.0, _out))


func _start_zooming() -> void:
	point_at(null, "")
	_zoom_at = Vector2.INF
	if _out >= 1.0:
		# The whole town fills the view, so nobody can see it move
		_looking_at = session.run.position
	if not shows_whole:
		follow_player()
	_zoom_to(1.0 if shows_whole else _out_before, ZOOM_SECONDS)


func _zoom_to(out: float, seconds: float) -> void:
	if _zooming != null:
		_zooming.kill()
	_zooming = create_tween().set_trans(Tween.TRANS_CUBIC)
	# A step of the wheel answers at once, and the long way gathers speed first
	_zooming.set_ease(Tween.EASE_IN_OUT if seconds > STEP_SECONDS else Tween.EASE_OUT)
	_zooming.tween_method(_set_out, _out, out, seconds)


func _set_out(out: float) -> void:
	if not _zoom_at.is_finite() or _is_following:
		_out = out
		return
	_out = out
	_looking_at = _zoom_to_spot - (_zoom_at - size / 2.0) / zoom()


func _map_rect() -> Rect2:
	return Rect2(to_screen(Vector2.ZERO), session.town.terrain.size * zoom())


func _draw() -> void:
	if session == null:
		return
	_labels.clear()
	draw_texture_rect(session.town.map, _map_rect(), false)
	for patch in session.town.patches:
		if patch.is_shown(session.run.finished):
			draw_texture_rect(
				patch.texture,
				Rect2(to_screen(patch.area.position), patch.area.size * zoom()),
				false
			)
	if _out > 0.0:
		draw_texture_rect(session.town.map_title, _map_rect(), false, Color(Color.WHITE, _out))
	_draw_night()
	if shows_grid and not shows_whole:
		_draw_grid()
	if session.travel.is_walking() and shows_route:
		_draw_route(
			session.travel.route.ahead(session.travel.walked),
			session.travel.route,
			session.travel.walked
		)
	for spot in _labelled():
		var at := to_screen(spot.position)
		var is_stall := spot is StallSpot
		draw_circle(at, 8.0, CandlelitStyles.INK, true, -1.0, true)
		draw_circle(
			at, 5.0, STALL_COLOUR if is_stall else CandlelitStyles.BRIGHT_GOLD, true, -1.0, true
		)
		if hovered != spot and is_stall and shows_whole:
			# The stalls are so close to everything else that their names would cover it
			continue
		if not _shows_prompt(spot):
			_draw_label(
				spot, at + Vector2(0, LABEL_DROP), session.run.name_of(spot), hovered == spot
			)
	_draw_people()
	_draw_prompts()


## What the player can do here goes on top of everything, and never under the player's own face
func _draw_prompts() -> void:
	var radius := lerpf(PLAYER_RADIUS, SMALL_PLAYER_RADIUS, _out)
	var taken: Array[Rect2] = [MapPainter.pin_box(to_screen(session.run.position), radius)]
	for spot in _labelled().filter(_shows_prompt):
		var at := to_screen(spot.position) + Vector2(0, LABEL_DROP)
		_draw_clear(spot, at, session.run.name_of(spot), hovered == spot, taken)
		_draw_clear(spot, at, SET_UP if spot is StallSpot else GO_IN, true, taken)
	if _person_radius() > SMALLEST_PERSON:
		for quest in session.quest_people().filter(_shows_prompt):
			var at := to_screen(quest.position) + Vector2(0, PROMPT_DROP)
			_draw_clear(quest, at, TALK, true, taken)


## Draws a label at a place, or under whatever is there already
func _draw_clear(thing: MapSpot, at: Vector2, text: String, lit: bool, taken: Array[Rect2]) -> void:
	taken.sort_custom(func(a: Rect2, b: Rect2) -> bool: return a.position.y < b.position.y)
	var box := MapPainter.label_box(at, text)
	for other in taken:
		if box.intersects(other):
			at.y += other.end.y + LABEL_GAP - box.position.y
			box = MapPainter.label_box(at, text)
	taken.append(box)
	_draw_label(thing, at, text, lit)


func _draw_people() -> void:
	# Further down the map is nearer, so it goes on top
	var person_radius := _person_radius()
	var people: Array[QuestDefinition] = []
	if person_radius > SMALLEST_PERSON:
		people = session.quest_people()
	people.sort_custom(
		func(a: QuestDefinition, b: QuestDefinition) -> bool: return a.position.y < b.position.y
	)
	for quest in people:
		var is_done := session.quests.is_done(quest)
		var edge := CandlelitStyles.PARCHMENT if is_done else CandlelitStyles.GOLD
		if hovered == quest:
			edge = CandlelitStyles.BRIGHT_GOLD
		var tip := to_screen(quest.position)
		var centre := MapPainter.pin(self, tip, person_radius, quest.person.face, edge)
		if not is_done and not shows_whole:
			_draw_badge(quest, centre + Vector2(person_radius, -person_radius) * 0.8)
	var radius := lerpf(PLAYER_RADIUS, SMALL_PLAYER_RADIUS, _out)
	MapPainter.pin(
		self, to_screen(_player_at), radius, session.town.player_face, CandlelitStyles.GOLD
	)


## A “!” before the player has heard about it, dots while it's going on, and a tick when the
## player can answer
func _draw_badge(quest: QuestDefinition, at: Vector2) -> void:
	if not session.quests.has_met(quest):
		MapPainter.badge(self, at, "!", CandlelitStyles.BRIGHT_GOLD)
	elif session.quests.is_ready(quest):
		MapPainter.badge(self, at, "✓", CandlelitStyles.READY)
	else:
		MapPainter.badge(self, at, "…", CandlelitStyles.PARCHMENT)


func _shows_prompt(spot: MapSpot) -> bool:
	return not session.travel.is_walking() and session.is_at(spot.position)


func _draw_label(thing: MapSpot, at: Vector2, text: String, lit: bool) -> void:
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
