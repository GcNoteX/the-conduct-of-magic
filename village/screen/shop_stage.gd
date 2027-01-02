class_name ShopStage
extends VillageStage

## The floor of the uncle's shop, seen from above. People walk in and wait, each with a candle that
## burns down. The player walks up to them to talk, enchants in the circle, and brings things back.
## The rules are in VillageSession.

signal wants_to_inspect(visitor: ShopOrder)
signal wants_to_enchant
## The player has read the page for the day and goes outside
signal went_out

const PERSON_SCALE := 0.56
const DOOR := Rect2(1512, 36, 296, 334)
const DOORSTEP := Vector2(1660, 420)
const START := Vector2(640, 790)
const BY_THE_CIRCLE := Vector2(560, 745)
const SPOTS: Array[Vector2] = [
	Vector2(960, 860),
	Vector2(1180, 800),
	Vector2(1090, 980),
	Vector2(1380, 900),
	Vector2(1480, 690),
	Vector2(1700, 720),
	Vector2(790, 960),
	Vector2(740, 560)
]
## How far from somebody the player stops
const TALKING := 150.0
const CANDLE_SCALE := 0.8
const ICON_SIZE := 64.0
const ICON_BESIDE := Vector2(66, -40)
const CARRIED_SIZE := 96.0
const CARRIED_GAP := 8.0
## When the candle starts to flicker
const NEARLY_GONE := 0.25
const FLICKER_SPEED := 9.0
const SHORTEST_STAY := 6.0
const LONGEST_STAY := 14.0
const FIRST_COMES_AFTER := 1.5
const JARS: Array[Vector2] = [
	Vector2(170, 244), Vector2(300, 244), Vector2(430, 244), Vector2(560, 244)
]
## How many of a reagent there are at least, for a jar to look that full
const JAR_LEVELS: Array[int] = [0, 1, 4, 8]
const PAGE_SCALE := 2.0

var art: ShopArt
var player: VillageWalker
var page: VillageThing

var _paths: TownPaths
var _floor := Control.new()
var _front := Control.new()
var _circle: VillageThing
var _door: VillageThing
var _jars: Array[VillageThing] = []
var _jar_notes: Array[Label] = []
var _people: Dictionary[ShopOrder, VillageWalker] = {}
## How long each stays where they are before they look around somewhere else
var _staying: Dictionary[ShopOrder, float] = {}
var _going_to: ShopOrder
## What to do once the player is there
var _then := Callable()
var _until_next := FIRST_COMES_AFTER
var _time := 0.0


func _init(new_art: ShopArt) -> void:
	super()
	art = new_art
	add_picture(art.room)
	_build_jars()
	_door = VillageThing.new()
	_door.position = DOOR.position
	_door.size = DOOR.size
	_door.has_hint_above = false
	_door.picked.connect(_on_door_picked)
	add_child(_door)
	_floor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_floor)
	add_keepsakes(art)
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
		_refresh_candle(visitor)
	sort_by_foot(_floor)


func show_session(new_session: VillageSession) -> void:
	super(new_session)
	_paths = TownPaths.new(session.village.shop_ground, [])
	_until_next = FIRST_COMES_AFTER
	_people.clear()
	_staying.clear()
	_forget()
	CandlelitStyles.clear(_floor)
	for part: Array in [[art.table, art.table_position], [art.bench, art.bench_position]]:
		var thing := VillageThing.new(part[0])
		thing.position = part[1]
		_floor.add_child(thing)
	_circle = VillageThing.new(art.block)
	_circle.position = art.block_position
	_circle.picked.connect(_on_circle_picked)
	_floor.add_child(_circle)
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


func refresh() -> void:
	super()
	_refresh_jars()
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
	if page != null:
		return
	_forget()
	player.walk_to(at)


func walker_of(visitor: ShopOrder) -> VillageWalker:
	return _people.get(visitor)


func circle() -> VillageThing:
	return _circle


func door() -> VillageThing:
	return _door


## Walks up to somebody, who stays put until the player gets there
func go_to(visitor: ShopOrder) -> void:
	_forget()
	var person := _people[visitor]
	person.stop()
	_going_to = visitor
	_then = _meet.bind(visitor)
	var side := signf(player.foot().x - person.foot().x)
	var beside := person.foot() + Vector2(TALKING * (side if side != 0.0 else 1.0), 6.0)
	if not _paths.can_stand(beside):
		beside = person.foot() - Vector2(TALKING * side, -6.0)
	player.walk_to(beside)


func _meet(visitor: ShopOrder) -> void:
	if visitor == session.run.job and visitor.is_finished():
		session.hand_over(visitor)
		SoundPlayer.play(Sounds.COINS_EARNED)
	else:
		wants_to_inspect.emit(visitor)


func _forget() -> void:
	_going_to = null
	_then = Callable()


func _on_player_arrived() -> void:
	var what := _then
	_forget()
	if what.is_valid():
		what.call()


func _on_circle_picked() -> void:
	_forget()
	_then = _use_circle
	player.walk_to(BY_THE_CIRCLE)


func _use_circle() -> void:
	var job := session.run.job
	if job == null:
		session.announced.emit("Talk to somebody first, and say yes.")
	elif job.is_finished():
		session.announced.emit("It’s done. Give it to %s." % job.person_name)
	else:
		wants_to_enchant.emit()


func _on_door_picked() -> void:
	if not session.can_close():
		return
	_forget()
	_then = _close
	player.walk_to(DOORSTEP)


func _close() -> void:
	session.close_shop()
	SoundPlayer.play(Sounds.STALL_PACKED)


func _on_visitor_came(visitor: ShopOrder) -> void:
	_add_person(visitor, DOORSTEP)
	_move_on(visitor)
	SoundPlayer.play(Sounds.VISITOR_ARRIVES)


func _on_visitor_left(visitor: ShopOrder) -> void:
	var person := _people[visitor]
	_people.erase(visitor)
	_staying.erase(visitor)
	if _going_to == visitor:
		_forget()
		player.stop()
	person.hint = ""
	CandlelitStyles.clear(person.above)
	person.arrived.connect(person.queue_free)
	person.walk_to(DOORSTEP)


func _on_said(visitor: ShopOrder, text: String) -> void:
	if _people.has(visitor):
		_people[visitor].say(text)


func _add_person(visitor: ShopOrder, at: Vector2) -> void:
	var person := VillageWalker.new(_paths, PERSON_SCALE)
	person.show_look(visitor.look)
	person.stand_at(at)
	person.picked.connect(go_to.bind(visitor))
	var candle := TextureRect.new()
	candle.name = "Candle"
	candle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	candle.scale = Vector2.ONE * CANDLE_SCALE
	person.above.add_child(candle)
	_floor.add_child(person)
	_people[visitor] = person
	_staying[visitor] = randf_range(SHORTEST_STAY, LONGEST_STAY)
	_refresh_candle(visitor)


func _stroll(visitor: ShopOrder, delta: float) -> void:
	if _going_to == visitor or _people[visitor].is_walking():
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


func _refresh_candle(visitor: ShopOrder) -> void:
	var candle := _people[visitor].above.get_node(^"Candle") as TextureRect
	var left := session.patience_left(visitor)
	candle.texture = VillageScreen.candle_for(art, left)
	candle.size = candle.texture.get_size()
	candle.position = Vector2(-candle.size.x / 2.0, -candle.size.y) * CANDLE_SCALE
	candle.modulate.a = 1.0
	if left < NEARLY_GONE:
		candle.modulate.a = 0.75 + 0.25 * sin(_time * FLICKER_SPEED)


func _refresh_hints() -> void:
	var job := session.run.job
	for visitor in _people:
		var person := _people[visitor]
		person.hint = "Talk to %s" % visitor.person_name
		for child in person.above.get_children():
			if child.name != "Candle":
				child.queue_free()
		if visitor == job:
			person.hint = "%s is waiting for this" % visitor.person_name
			if job.is_finished():
				person.hint = "Give it to %s" % visitor.person_name
			var icon := _icon(job, ICON_SIZE)
			icon.position = ICON_BESIDE - icon.size / 2.0
			person.above.add_child(icon)
	_circle.hint = "The enchanting circle"
	if job != null and not job.is_finished():
		_circle.hint = "Put %s on %s" % [job.shape.display_name, job.goods.counted(1)]
	var coming := session.run.queue.size()
	_door.hint = "%d still to come today" % coming
	if session.can_close():
		_door.hint = "Close the shop for today"
	elif coming == 0:
		_door.hint = "Nobody else is coming today"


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
		lines.append(
			"Said yes to %d that broke a rule: −%d gold" % [notes.rules_broken, notes.fines]
		)
	if notes.missed > 0:
		lines.append("Turned away %d that you could have helped" % notes.missed)
	if notes.rules_broken + notes.missed + notes.gave_up == 0:
		lines.append("No mistakes")
	return "\n".join(lines)


func _build_jars() -> void:
	for at in JARS:
		var jar := add_thing(art.jars[0].levels[0], at)
		_jars.append(jar)
		_jar_notes.append(
			write_on(jar, "", Rect2(0, 48, jar.size.x, 46), 32, CandlelitStyles.CREAM)
		)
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
				_jars[i].show_texture(jar.levels[level])
		_jars[i].hint = "%s. %s" % [reagents[i].display_name, reagents[i].summary]
		_jar_notes[i].text = str(count)
