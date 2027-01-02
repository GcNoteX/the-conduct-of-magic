class_name VillageMapStage
extends VillageStage

## The village in the evening: a map on the table, with a pin for the player. The pin goes where
## they click, along the roads, and into places. Places that aren't open yet are only faint.

signal wants_to_visit(place: VillagePlace)
signal wants_to_sleep

const SPEED := 230.0
const TITLE := Rect2(425, 126, 345, 66)
const TITLE_SIZE := 42
const PIN_SCALE := 0.24
const TAG_DETAIL := 0.5
## How much of a ribbon stays as it is when it gets longer, in pixels of the drawing
const TAG_ENDS := 36
const TAG_ROOM := 30.0
const TAG_RISE := 6.0
## Of the height of the ribbon, where the words go
const TAG_WORDS := 0.88
const NAME_SIZE := 21
const NOTEBOOK_ABOVE_PURSE := Vector2(122, 880)
const ROUTE_INK := Color("8f2a1c")
const ROUTE_WIDTH := 5.0
const ROUTE_DASH := 12.0
const ROUTE_GAP := 22.0
const CROSS := 11.0

var player: VillageWalker

var _art: ShopArt
var _paths: TownPaths
var _route := Control.new()
var _things := Control.new()
var _going_to := Vector2.INF
var _then := Callable()


func _init(art: ShopArt) -> void:
	super()
	_art = art
	add_picture(art.ground).scale = PAINTED / art.ground.get_size()
	write_on(self, "The village", TITLE, TITLE_SIZE)
	for layer: Control in [_things, _route]:
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(layer)
	_route.draw.connect(_draw_route)
	add_keepsakes(art, NOTEBOOK_ABOVE_PURSE)


func _process(_delta: float) -> void:
	if player != null and is_visible_in_tree():
		_route.queue_redraw()


func show_session(new_session: VillageSession) -> void:
	super(new_session)
	_paths = TownPaths.new(session.village.ground, [])
	start_at_home()


func refresh() -> void:
	super()
	CandlelitStyles.clear(_things)
	for place in session.village.places:
		# Somebody who only passes through isn't there at all on other days
		if place.every_days == 0 or session.is_open(place):
			_add_place(place)
	var home := _add_building(_art.shop_building, _art.shop_position)
	home.has_hint_above = false
	home.hint = "Go home and sleep"
	home.picked.connect(_go.bind(_art.shop_door, wants_to_sleep.emit))
	_add_tag(home, "The shop", _art.map_tag_shop, CandlelitStyles.CREAM)
	if player == null:
		player = VillageWalker.new(_paths, 1.0)
		player.show_texture(_art.map_player, PIN_SCALE)
		player.speed = SPEED
		player.is_enabled = false
		player.stand_at(_art.shop_door)
		player.arrived.connect(_on_arrived)
		add_child(player)


## Puts the player in front of the shop, for a new evening
func start_at_home() -> void:
	if player != null:
		player.queue_free()
		player = null
	_going_to = Vector2.INF
	_then = Callable()


func pick_ground(at: Vector2) -> void:
	_go(at, Callable())


func _add_place(place: VillagePlace) -> void:
	var thing := _add_building(place.building, place.building_position)
	if not session.is_open(place):
		thing.set_faint(true)
		thing.hint = "%s. Not open yet." % place.display_name
		return
	thing.has_hint_above = place.name_is_below
	var in_a_sentence := place.display_name.left(1).to_lower() + place.display_name.substr(1)
	thing.hint = "Go to %s" % in_a_sentence
	thing.picked.connect(_go.bind(place.position, wants_to_visit.emit.bind(place)))
	if session.is_new(place):
		_add_tag(thing, "New: %s" % in_a_sentence, _art.map_tag_new)
	else:
		_add_tag(thing, place.display_name, _art.map_tag)


func _add_building(texture: Texture2D, at: Vector2) -> VillageThing:
	var out := VillageThing.new()
	out.show_texture(texture, 1.0 / _art.map_detail)
	out.position = at
	_things.add_child(out)
	return out


## A ribbon over a place with its name on it, as long as the name
func _add_tag(
	on: VillageThing, text: String, ribbon: Texture2D, colour: Color = CandlelitStyles.INK
) -> void:
	var words := on.add_note(text, Vector2.ZERO, NAME_SIZE)
	words.add_theme_color_override(&"font_color", colour)
	var tag := NinePatchRect.new()
	tag.texture = ribbon
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.patch_margin_left = TAG_ENDS
	tag.patch_margin_right = TAG_ENDS
	tag.scale = Vector2.ONE * TAG_DETAIL
	tag.size = Vector2(words.size.x + TAG_ROOM * 2.0, 0.0) / TAG_DETAIL
	tag.size.y = ribbon.get_height()
	var seen := tag.size * TAG_DETAIL
	tag.position = Vector2((on.size.x - seen.x) / 2.0, -seen.y + TAG_RISE)
	# The hint goes on the other side of the building
	if on.has_hint_above:
		tag.position.y = on.size.y - TAG_RISE
	on.add_child(tag)
	on.move_child(tag, words.get_index())
	words.position = tag.position + (seen * Vector2(1.0, TAG_WORDS) - words.size) / 2.0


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


## Dashes of red ink along the way, and a cross where it ends
func _draw_route() -> void:
	if player == null or not player.is_walking():
		return
	var way := player.way_ahead()
	var along := ROUTE_GAP
	for i in range(1, way.size()):
		var length := way[i - 1].distance_to(way[i])
		var ahead := way[i - 1].direction_to(way[i])
		while along < length:
			var start := way[i - 1] + ahead * along
			var end := way[i - 1] + ahead * minf(along + ROUTE_DASH, length)
			_route.draw_line(start, end, ROUTE_INK, ROUTE_WIDTH, true)
			along += ROUTE_GAP
		along -= length
	for corner: Vector2 in [Vector2(CROSS, CROSS), Vector2(CROSS, -CROSS)]:
		_route.draw_line(_going_to - corner, _going_to + corner, ROUTE_INK, ROUTE_WIDTH, true)
