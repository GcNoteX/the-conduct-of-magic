class_name ShopStage
extends VillageStage

## The floor of the uncle's shop, looking down at it. People walk in and wait their turn. Whoever is
## first puts what they brought and their card on the counter, where a candle burns down for them.
## The player takes the item to do the work, looks closer at the card, or rings the bell to say no,
## then enchants it at the small table and brings it back. The rules are in VillageSession.

signal wants_to_inspect(visitor: ShopOrder)
signal wants_to_enchant
## Somebody has put their things on the counter
signal came_to_counter
## The player has read the page for the day and goes outside
signal went_out

const PERSON_SCALE := 0.49
## How many pixels of the drawings go in one of the room
const ROOM_DETAIL := 1.5
const PROP_DETAIL := 3.0
const BELL_DETAIL := 6.0
const DOOR := Rect2(360, 92, 228, 212)
## The top left corner of the enchanting table, and where the light floats over it
const TABLE_AT := Vector2(1326.7, 588.7)
const TABLE_SHADOW := 30.0
const LIGHTS_AT := Vector2(43.3, -18.0)
const LIGHTS_RISE := 5.0
const LIGHTS_SPEED := 1.6
const SHELF := Rect2(1735, 116, 131, 236)
const DOORSTEP := Vector2(452, 375)
const START := Vector2(1240, 880)
const BY_THE_TABLE := Vector2(1275, 735)
const BY_THE_SHELF := Vector2(1790, 410)
## Where a customer stands, and where the player does
const BEFORE_COUNTER := Vector2(900, 690)
const BEHIND_COUNTER := Vector2(1185, 690)
const SPOTS: Array[Vector2] = [
	Vector2(750, 760),
	Vector2(610, 690),
	Vector2(470, 790),
	Vector2(690, 880),
	Vector2(780, 560),
	Vector2(560, 540),
	Vector2(400, 620),
	Vector2(840, 940)
]
## On the counter: where the middle of each thing goes
const ITEM_AT := Vector2(1044, 586)
const CARD_AT := Vector2(1028, 690)
const BELL_AT := Vector2(1080, 668)
const ITEM_SIZE := 84.0
## The candle of whoever is being served
const CANDLE_AT := Vector2(1082, 742)
const CANDLE_SCALE := 0.5
## With less of their patience left than this, the others say that they want to go
const IMPATIENT_BELOW := 0.34
const SECONDS_BETWEEN_GRUMBLES := 9.0
const CARRIED_SIZE := 72.0
const CARRIED_GAP := 6.0
## When the candle starts to flicker
const NEARLY_GONE := 0.25
const FLICKER_SPEED := 9.0
const SHORTEST_STAY := 6.0
const LONGEST_STAY := 14.0
const FIRST_COMES_AFTER := 1.5
const JARS: Array[Vector2] = [
	Vector2(1169, 173), Vector2(1250, 173), Vector2(1331, 173), Vector2(1411, 173)
]
const JAR_COUNT := Rect2(0, 34, 57, 36)
const JAR_COUNT_SIZE := 25
## How many of a reagent there are at least, for a jar to look that full
const JAR_LEVELS: Array[int] = [0, 1, 4, 8]
const NOTEBOOK_ABOVE_PURSE := Vector2(122, 880)
const PAGE_SCALE := 2.0

var art: ShopArt
var player: VillageWalker
var page: VillageThing

var _paths: TownPaths
var _floor := Control.new()
var _front := Control.new()
var _table: VillageThing
var _lights: TextureRect
var _door: VillageThing
var _shelf: VillageThing
var _counter: VillageThing
## What the first in line has put down
var _put_down: Control
var _candle: VillageThing
var _jars: Array[VillageThing] = []
var _jar_notes: Array[Label] = []
var _people: Dictionary[ShopOrder, VillageWalker] = {}
## How long each stays where they are before they look around somewhere else
var _staying: Dictionary[ShopOrder, float] = {}
var _until_grumble: Dictionary[ShopOrder, float] = {}
## Who stands at the counter, once they are there
var _served: ShopOrder
## What to do once the player is there
var _then := Callable()
var _until_next := FIRST_COMES_AFTER
var _time := 0.0


func _init(new_art: ShopArt) -> void:
	super()
	art = new_art
	var room := add_picture(art.room)
	room.scale = Vector2.ONE / ROOM_DETAIL
	_build_jars()
	_door = _add_place(DOOR, _on_door_picked)
	_shelf = _add_place(SHELF, _on_shelf_picked)
	_floor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_floor)
	add_keepsakes(art, NOTEBOOK_ABOVE_PURSE)
	_front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_front)


func _process(delta: float) -> void:
	if session == null or not is_visible_in_tree() or not session.is_shop_open():
		return
	_time += delta
	session.wait(delta)
	_until_next -= delta
	if _until_next <= 0.0 and session.has_room():
		_until_next = session.village.seconds_between_visitors
		session.let_in()
	for visitor in _people:
		_stroll(visitor, delta)
		_grumble(visitor, delta)
	_lights.position.y = LIGHTS_AT.y + LIGHTS_RISE * sin(_time * LIGHTS_SPEED)
	_refresh_candle()
	sort_by_foot(_floor)


func show_session(new_session: VillageSession) -> void:
	super(new_session)
	_paths = TownPaths.new(session.village.shop_ground, [])
	_until_next = FIRST_COMES_AFTER
	_people.clear()
	_staying.clear()
	_until_grumble.clear()
	_served = null
	_then = Callable()
	CandlelitStyles.clear(_floor)
	_build_counter()
	_build_table()
	player = VillageWalker.new(_paths, PERSON_SCALE)
	player.show_look(session.village.player_look)
	player.stand_at(START)
	player.arrived.connect(_on_player_arrived)
	_floor.add_child(player)
	session.visitor_came.connect(_on_visitor_came)
	session.visitor_left.connect(_on_visitor_left)
	session.said.connect(_on_said)
	for i in session.run.inside.size():
		_add_person(session.run.inside[i], SPOTS[i])
	_call_next()


func refresh() -> void:
	super()
	_refresh_jars()
	_lay_on_counter()
	_refresh_hints()
	_show_carried()
	CandlelitStyles.clear(_front)
	page = null
	if not session.is_shop_open():
		_build_page()


func things() -> Array[VillageThing]:
	if page != null:
		return [page]
	return super()


func pick_ground(at: Vector2) -> void:
	if page == null:
		_go(at, Callable())


func walker_of(visitor: ShopOrder) -> VillageWalker:
	return _people.get(visitor)


func enchanting_table() -> VillageThing:
	return _table


func counter() -> VillageThing:
	return _counter


func door() -> VillageThing:
	return _door


## Who stands at the counter with their things on it, or nobody
func served() -> ShopOrder:
	return _served


## Walks behind the counter and does this there, if the same customer is still waiting
func go_to_counter(then: Callable) -> void:
	_go(BEHIND_COUNTER, _with_customer.bind(_served, then))


func _with_customer(visitor: ShopOrder, then: Callable) -> void:
	player.face(true)
	if visitor != null and visitor == _served:
		then.call(visitor)


func _go(to: Vector2, then: Callable) -> void:
	_then = then
	player.walk_to(to)


func _on_player_arrived() -> void:
	var what := _then
	_then = Callable()
	if what.is_valid():
		what.call()


func _take(visitor: ShopOrder) -> void:
	if session.take(visitor):
		SoundPlayer.play(Sounds.STALL_PACKED)
	elif not visitor.is_taken:
		session.announced.emit(session.why_not(visitor))


func _ring_bell(visitor: ShopOrder) -> void:
	session.turn_away(visitor)


## Hands over what is done, or hears again what they want
func _talk(visitor: ShopOrder) -> void:
	if session.hand_over(visitor):
		SoundPlayer.play(Sounds.COINS_EARNED)
	elif not visitor.is_taken:
		_people[visitor].say(visitor.words, INF)


func _on_person_picked(visitor: ShopOrder) -> void:
	if visitor == _served:
		go_to_counter(_talk)
	elif visitor != session.run.first_in_line():
		session.announced.emit(session.why_not(visitor))


func _on_table_picked() -> void:
	_go(BY_THE_TABLE, _use_table)


func _use_table() -> void:
	player.face(false)
	var job := session.run.job
	if job == null:
		session.announced.emit("Take something from the counter first.")
	elif job.is_finished():
		session.announced.emit("It’s done. Give it to %s." % job.person_name)
	else:
		wants_to_enchant.emit()


## For somebody who wants something the shop has to have
func _on_shelf_picked() -> void:
	var visitor := _served
	_go(
		BY_THE_SHELF,
		func() -> void:
			if visitor != null and visitor == _served and not visitor.brings_item:
				_take(visitor)
	)


func _on_door_picked() -> void:
	if not session.can_close():
		return
	_go(DOORSTEP, _close)


func _close() -> void:
	session.close_shop()
	SoundPlayer.play(Sounds.STALL_PACKED)


func _on_visitor_came(visitor: ShopOrder) -> void:
	_add_person(visitor, DOORSTEP)
	_move_on(visitor)
	_call_next()
	SoundPlayer.play(Sounds.VISITOR_ARRIVES)


func _on_visitor_left(visitor: ShopOrder) -> void:
	var person := _people[visitor]
	_people.erase(visitor)
	_staying.erase(visitor)
	_until_grumble.erase(visitor)
	if _served == visitor:
		_served = null
	person.hint = ""
	person.is_enabled = false
	CandlelitStyles.clear(person.above)
	person.arrived.disconnect(_on_person_arrived)
	person.arrived.connect(person.queue_free)
	person.walk_to(DOORSTEP)
	_call_next()


func _on_said(visitor: ShopOrder, text: String) -> void:
	if _people.has(visitor):
		_people[visitor].say(text)


func _add_person(visitor: ShopOrder, at: Vector2) -> void:
	var person := VillageWalker.new(_paths, PERSON_SCALE)
	person.show_look(visitor.look)
	person.stand_at(at)
	person.picked.connect(_on_person_picked.bind(visitor))
	person.arrived.connect(_on_person_arrived.bind(visitor))
	_floor.add_child(person)
	_people[visitor] = person
	_staying[visitor] = randf_range(SHORTEST_STAY, LONGEST_STAY)


## Whoever is first now goes to the counter
func _call_next() -> void:
	var first := session.run.first_in_line()
	if first == null or first == _served:
		return
	var person := _people[first]
	person.set_meta(&"spot", BEFORE_COUNTER)
	person.walk_to(BEFORE_COUNTER)


func _on_person_arrived(visitor: ShopOrder) -> void:
	if visitor != session.run.first_in_line() or visitor == _served:
		return
	_served = visitor
	_people[visitor].face(false)
	if not visitor.is_taken:
		_people[visitor].say(visitor.words, INF)
	refresh()
	came_to_counter.emit()


func _stroll(visitor: ShopOrder, delta: float) -> void:
	if visitor == session.run.first_in_line() or _people[visitor].is_walking():
		return
	_staying[visitor] -= delta
	if _staying[visitor] <= 0.0:
		_move_on(visitor)


func _move_on(visitor: ShopOrder) -> void:
	_staying[visitor] = randf_range(SHORTEST_STAY, LONGEST_STAY)
	var free := SPOTS.filter(_is_free)
	if not free.is_empty():
		var person := _people[visitor]
		var spot: Vector2 = free.pick_random()
		person.set_meta(&"spot", spot)
		person.walk_to(spot)


func _is_free(spot: Vector2) -> bool:
	return _people.values().all(
		func(p: VillageWalker) -> bool: return p.get_meta(&"spot", Vector2.INF) != spot
	)


## Says now and then that they want to go, for somebody who still waits for their turn
func _grumble(visitor: ShopOrder, delta: float) -> void:
	if visitor == _served or session.patience_left(visitor) > IMPATIENT_BELOW:
		return
	_until_grumble[visitor] = _until_grumble.get(visitor, 0.0) - delta
	if _until_grumble[visitor] <= 0.0:
		_until_grumble[visitor] = SECONDS_BETWEEN_GRUMBLES
		var words := session.village.impatient_words
		_people[visitor].say(words[randi() % words.size()])


func _refresh_candle() -> void:
	_candle.visible = _served != null
	if _served == null:
		return
	var left := session.patience_left(_served)
	_candle.show_texture(VillageScreen.candle_for(art, left), CANDLE_SCALE)
	_candle.stand_at(CANDLE_AT - _counter.position)
	_candle.modulate.a = 1.0
	if left < NEARLY_GONE:
		_candle.modulate.a = 0.75 + 0.25 * sin(_time * FLICKER_SPEED)


func _refresh_hints() -> void:
	var job := session.run.job
	for visitor in _people:
		_people[visitor].hint = "%s is waiting" % visitor.person_name
	_counter.hint = ""
	if _served != null:
		_people[_served].hint = "Ask %s again" % _served.person_name
		if _served == job:
			_people[_served].hint = "%s is waiting for this" % _served.person_name
			if job.is_finished():
				_people[_served].hint = "Give it to %s" % _served.person_name
				_counter.hint = _people[_served].hint
	_table.hint = "The enchanting table"
	if job != null and not job.is_finished():
		_table.hint = "Put %s on %s" % [job.shape.display_name, job.goods.counted(1)]
	_shelf.hint = _shelf_hint()
	var coming := session.run.queue.size()
	_door.hint = "%d still to come today" % coming
	if session.can_close():
		_door.hint = "Close the shop for today"
	elif coming == 0:
		_door.hint = "Nobody else is coming today"


func _shelf_hint() -> String:
	if _served != null and not _served.brings_item and not _served.is_taken:
		var why_not := session.why_not(_served)
		if why_not.is_empty():
			return "Take %s for %s" % [_served.goods.counted(1), _served.person_name]
		return why_not
	var there: PackedStringArray = []
	for goods in session.village.items:
		if session.bench.item_count(goods) > 0:
			there.append(goods.counted(session.bench.item_count(goods)))
	return "Your shelf: %s" % (", ".join(there) if not there.is_empty() else "nothing to sell yet")


## What they brought, their card and the bell, as long as there is something to decide
func _lay_on_counter() -> void:
	CandlelitStyles.clear(_put_down)
	if _served == null or _served.is_finished():
		return
	if _served.brings_item and not _served.is_taken:
		var item := _icon(_served, ITEM_SIZE)
		item.hint = "Take it to do it"
		_put(item, ITEM_AT, _take)
	var is_garrison := _served.is_from_garrison()
	var card := VillageThing.new()
	card.show_texture(
		art.small_card_garrison if is_garrison else art.small_card_villager, 1.0 / PROP_DETAIL
	)
	card.hint = "Look closer"
	_put(card, CARD_AT, wants_to_inspect.emit)
	var bell := VillageThing.new()
	bell.show_texture(art.bell, 1.0 / BELL_DETAIL)
	bell.hint = "Ring to say no to %s" % _served.person_name
	_put(bell, BELL_AT, _ring_bell)


func _put(thing: VillageThing, middle: Vector2, does: Callable) -> void:
	thing.position = middle - thing.size / 2.0 - _counter.position
	thing.picked.connect(go_to_counter.bind(does))
	_put_down.add_child(thing)


## What the player has in their hands
func _show_carried() -> void:
	CandlelitStyles.clear(player.above)
	var job := session.run.job
	if job == null:
		return
	var icon := _icon(job, CARRIED_SIZE)
	icon.position = Vector2(-icon.size.x / 2.0, -icon.size.y - CARRIED_GAP)
	player.above.add_child(icon)
	if job.is_finished():
		icon.add_glow(job.shape.colour)


func _icon(visitor: ShopOrder, room: float) -> VillageThing:
	var texture := visitor.goods.icon
	var out := VillageThing.new()
	out.show_texture(texture, room / maxf(texture.get_width(), texture.get_height()))
	return out


## Somewhere in the picture of the room that can be picked
func _add_place(area: Rect2, on_picked: Callable) -> VillageThing:
	var out := VillageThing.new()
	out.position = area.position
	out.size = area.size
	out.has_hint_above = false
	out.picked.connect(on_picked)
	add_child(out)
	return out


func _build_counter() -> void:
	_counter = VillageThing.new()
	_counter.show_texture(art.counter, 1.0 / ROOM_DETAIL)
	_counter.position = art.counter_position
	_counter.picked.connect(go_to_counter.bind(_talk))
	_floor.add_child(_counter)
	_put_down = Control.new()
	_put_down.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_counter.add_child(_put_down)
	_candle = VillageThing.new()
	_candle.is_enabled = false
	_counter.add_child(_candle)


func _build_table() -> void:
	_table = VillageThing.new()
	_table.show_texture(art.enchanting_table, 1.0 / PROP_DETAIL)
	_table.position = TABLE_AT
	_table.base = TABLE_SHADOW
	_table.picked.connect(_on_table_picked)
	_floor.add_child(_table)
	_lights = TextureRect.new()
	_lights.texture = art.table_lights
	_lights.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lights.scale = Vector2.ONE / PROP_DETAIL
	_lights.position = LIGHTS_AT
	_table.add_child(_lights)


func _build_page() -> void:
	var shade := ColorRect.new()
	shade.color = Color(CandlelitStyles.NIGHT, 0.55)
	shade.size = PAINTED
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.add_child(shade)
	page = VillageThing.new()
	page.show_texture(art.page, PAGE_SCALE)
	page.position = (PAINTED - page.size) / 2.0
	page.hint = "Go outside"
	page.has_hint_above = false
	page.picked.connect(went_out.emit)
	_front.add_child(page)
	write_on(page, "The end of day %d" % session.run.day, Rect2(50, 20, 640, 90), 46)
	var notes := write_on(page, _page_text(), Rect2(70, 140, 480, 300), 27)
	notes.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	write_on(
		page, "Click to go outside", Rect2(70, 450, 480, 60), 24, Color(CandlelitStyles.INK, 0.7)
	)


func _page_text() -> String:
	var notes := session.run.today
	var lines: PackedStringArray = [
		"Handed over: %d, for %d gold" % [notes.handed_over, notes.earned],
		"Turned away: %d" % notes.turned_away,
	]
	if notes.gave_up > 0:
		lines.append("Got tired of waiting: %d" % notes.gave_up)
	if notes.rules_broken > 0:
		lines.append("Did %d that broke a rule: −%d gold" % [notes.rules_broken, notes.fines])
	if notes.missed > 0:
		lines.append("Turned away %d that you could have helped" % notes.missed)
	if notes.rules_broken + notes.missed + notes.gave_up == 0:
		lines.append("No mistakes")
	return "\n".join(lines)


func _build_jars() -> void:
	for at in JARS:
		var jar := add_thing(art.jars[0].levels[0], at, 1.0 / PROP_DETAIL)
		_jars.append(jar)
		_jar_notes.append(write_on(jar, "", JAR_COUNT, JAR_COUNT_SIZE, CandlelitStyles.CREAM))
		outline(_jar_notes[-1])


func _refresh_jars() -> void:
	var reagents := session.bench.reagents()
	for i in _jars.size():
		_jars[i].visible = i < reagents.size()
		if i >= reagents.size():
			continue
		var count := session.bench.reagent_count(reagents[i])
		var level := 0
		for step in JAR_LEVELS.size():
			if count >= JAR_LEVELS[step]:
				level = step
		for jar in art.jars:
			if jar.reagent == reagents[i]:
				_jars[i].show_texture(jar.levels[level], 1.0 / PROP_DETAIL)
		_jars[i].hint = "%s. %s" % [reagents[i].display_name, reagents[i].summary]
		_jar_notes[i].text = str(count)
