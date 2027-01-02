class_name VillageMapStage
extends VillageStage

## The village in the evening, as a map seen from above. The player walks where they click, and
## goes into places. Up close the view follows them, and the wheel shows the whole map.

signal wants_to_visit(place: VillagePlace)
signal wants_to_sleep

const PERSON_SCALE := 0.34
const ZOOM_SECONDS := 0.35
const FOLLOWING := 5.0
const NAME_SIZE := 27
const NAME_RISE := -16.0
## Somebody at the door of a building is this much in front of it
const DOOR_ROOM := 8.0
const ROUTE_DOT := 7.0
const ROUTE_GAP := 30.0
const MARKER := 20.0

var player: VillageWalker
var shows_whole := false

var _art: ShopArt
var _paths: TownPaths
var _world := Control.new()
var _route := Control.new()
var _things := Control.new()
var _going_to := Vector2.INF
var _then := Callable()
## 0 up close and 1 for the whole map
var _out := 0.0
var _looking_at := Vector2.ZERO


func _init(art: ShopArt) -> void:
	super()
	_art = art
	for layer: Control in [_world, _route, _things]:
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_world)
	var ground := TextureRect.new()
	ground.texture = art.ground
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world.add_child(ground)
	_world.add_child(_route)
	_world.add_child(_things)
	_route.draw.connect(_draw_route)
	add_keepsakes(art)


func _process(delta: float) -> void:
	if player == null or not is_visible_in_tree():
		return
	_out = move_toward(_out, 1.0 if shows_whole else 0.0, delta / ZOOM_SECONDS)
	_looking_at = _looking_at.lerp(player.foot(), 1.0 - exp(-FOLLOWING * delta))
	_place_world()
	_route.queue_redraw()
	sort_by_foot(_things)


func show_session(new_session: VillageSession) -> void:
	super(new_session)
	_paths = TownPaths.new(session.village.ground, [])
	player = null


func refresh() -> void:
	super()
	var at := player.foot() if player != null else _art.shop_door
	CandlelitStyles.clear(_things)
	for place in session.village.places:
		# Somebody who only passes through isn't there at all on other days
		if place.every_days == 0 or session.is_open(place):
			_add_place(place)
	var home := _add_building(_art.shop_building, _art.shop_position, _art.shop_door, "The shop")
	home.hint = "Go home and sleep"
	home.picked.connect(_go.bind(_art.shop_door, wants_to_sleep.emit))
	player = VillageWalker.new(_paths, PERSON_SCALE)
	player.show_look(session.village.player_look)
	player.stand_at(at)
	player.arrived.connect(_on_arrived)
	_things.add_child(player)
	_looking_at = at
	_place_world()


## Puts the player in front of the shop, for a new evening
func start_at_home() -> void:
	player = null
	_going_to = Vector2.INF


func pick_ground(at: Vector2) -> void:
	_go(_world.get_transform().affine_inverse() * at, Callable())


func zoom_by(steps: int) -> void:
	shows_whole = steps > 0


func _add_place(place: VillagePlace) -> void:
	var is_open := session.is_open(place)
	var sign_text := place.display_name if is_open else ""
	if session.is_new(place):
		sign_text = "New: %s" % _in_a_sentence(place)
	var thing := _add_building(place.building, place.building_position, place.position, sign_text)
	thing.set_meta(&"place", place)
	if not is_open:
		thing.set_dark(true)
		thing.hint = "%s. Not open yet." % place.display_name
		return
	thing.hint = "Go to %s" % _in_a_sentence(place)
	var visit := wants_to_visit.emit.bind(place)
	thing.picked.connect(_go.bind(place.position, visit))
	var keeper := VillageWalker.new(_paths, PERSON_SCALE)
	keeper.show_person(place.keeper)
	keeper.stand_at(place.keeper_position)
	keeper.hint = thing.hint
	keeper.picked.connect(_go.bind(place.position, visit))
	_things.add_child(keeper)


func _in_a_sentence(place: VillagePlace) -> String:
	return place.display_name.left(1).to_lower() + place.display_name.substr(1)


func _add_building(
	texture: Texture2D, at: Vector2, door: Vector2, display_name: String
) -> VillageThing:
	var out := VillageThing.new(texture)
	out.position = at
	out.base = at.y + out.size.y - door.y + DOOR_ROOM
	_things.add_child(out)
	if not display_name.is_empty():
		outline(out.add_note(display_name, Vector2(out.size.x / 2.0, NAME_RISE), NAME_SIZE))
	return out


func _go(to: Vector2, then: Callable) -> void:
	_then = then
	_going_to = _paths.nearest_ground(to)
	player.walk_to(to)


func _on_arrived() -> void:
	_going_to = Vector2.INF
	var what := _then
	_then = Callable()
	if what.is_valid():
		what.call()


func _place_world() -> void:
	var map := _art.ground.get_size()
	var whole := maxf(PAINTED.x / map.x, PAINTED.y / map.y)
	var by := pow(whole, _out)
	_world.scale = Vector2.ONE * by
	_world.position = (PAINTED / 2.0 - _looking_at * by).clamp(PAINTED - map * by, Vector2.ZERO)


## Dots along the way, and a ring where it ends
func _draw_route() -> void:
	if player == null or not player.is_walking():
		return
	var way := player.way_ahead()
	var along := ROUTE_GAP
	for i in range(1, way.size()):
		var length := way[i - 1].distance_to(way[i])
		while along < length:
			_route.draw_circle(
				way[i - 1].lerp(way[i], along / length), ROUTE_DOT, CandlelitStyles.INK
			)
			_route.draw_circle(
				way[i - 1].lerp(way[i], along / length), ROUTE_DOT * 0.6, CandlelitStyles.CREAM
			)
			along += ROUTE_GAP
		along -= length
	_route.draw_arc(_going_to, MARKER, 0.0, TAU, 32, CandlelitStyles.INK, 11.0, true)
	_route.draw_arc(_going_to, MARKER, 0.0, TAU, 32, CandlelitStyles.BRIGHT_GOLD, 5.0, true)
