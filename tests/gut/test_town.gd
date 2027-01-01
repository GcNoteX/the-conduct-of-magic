extends GutTest

## The town prototype: walking, energy, resting, shops, requests, saving, and a bot that plays
## whole runs

const TOWN := preload("res://town/content/town.tres")
const SCENE := preload("res://town/town.tscn")
const SAVE := "user://test_town_run.tres"
const DAYS_TO_WIN := 15

var session: TownSession


func before_each() -> void:
	session = TownSession.new(TOWN, null, 1)


func after_all() -> void:
	DirAccess.remove_absolute(SAVE)


func test_every_request_can_be_made_and_reached() -> void:
	for place in TOWN.places:
		for lesson in place.lessons:
			session.run.shapes.append(lesson.shape)
	var bot := TownBot.new(session)
	for definition in TOWN.requests:
		assert_not_null(session.travel.plan_route(definition.position), definition.id)
		if definition.wish != null:
			assert_not_null(bot.design_for(definition), definition.id)


func test_the_bridge_is_a_shortcut_once_mended() -> void:
	var forest := _definition(&"ward_ring").position
	var before := session.travel.plan_route(forest).total_minutes()
	_finish(_definition(&"bridge"))
	var after := session.travel.plan_route(forest).total_minutes()
	assert_lt(after, before * 0.7)


func test_only_walking_uses_energy() -> void:
	var market := _place(&"market")
	session.buy(market, 0)
	session.advance(300.0)
	assert_eq(session.run.energy, TownTravel.FULL_ENERGY)
	_walk_to(market.position)
	assert_lt(session.run.energy, TownTravel.FULL_ENERGY)
	assert_true(session.is_at(market.position))


func test_stops_when_energy_runs_out() -> void:
	watch_signals(session.travel)
	session.run.energy = 1.0
	_walk_to(_place(&"camp").position)
	assert_eq(session.run.energy, 0.0)
	assert_signal_emitted(session.travel, "ran_out_of_energy")
	assert_false(session.is_at(_place(&"camp").position))


func test_a_bed_is_faster_than_the_ground() -> void:
	session.run.energy = 0.0
	assert_almost_eq(
		session.travel.energy_after_rest(60.0, true),
		session.travel.energy_after_rest(120.0, false),
		0.01
	)
	assert_almost_eq(
		session.travel.energy_after_rest(session.travel.minutes_to_full(true), true), 100.0, 0.01
	)


func test_missing_a_deadline_keeps_the_item() -> void:
	var request := _ask(_definition(&"dagger_plain"))
	session.requests.agree_to(request)
	session.run.bag.add(request.definition.goods)
	session.advance(request.definition.hours * TownClock.HOUR + 1.0)
	assert_eq(request.state, TownRequest.State.MISSED)
	assert_does_not_have(session.run.requests, request)
	assert_eq(session.run.bag.count_of(request.definition.goods), 1)


func test_no_rush_means_no_rush() -> void:
	var request := _ask(_definition(&"flame_dagger"))
	session.requests.agree_to(request)
	session.advance(TownClock.DAY * 20)
	assert_eq(request.state, TownRequest.State.TAKEN)


func test_handing_over_needs_the_right_enchantment() -> void:
	var request := _ask(_definition(&"flame_dagger"))
	session.requests.agree_to(request)
	session.run.bag.add(request.definition.goods)
	assert_true(session.requests.answers_to(request).is_empty(), "a plain one isn't enough")
	var design := TownBot.new(session).design_for(request.definition)
	for reagent in design.reagents:
		session.run.bag.add(_goods_of(reagent))
	session.enchant(session.run.bag.contents[0], design)
	assert_true(session.run.bag.reagents().is_empty(), "the reagents are used up")
	var gold := session.run.gold
	session.requests.hand_over(request)
	assert_eq(request.state, TownRequest.State.DONE)
	assert_eq(session.run.gold, gold + request.definition.pay)
	assert_true(session.run.bag.contents.is_empty())
	assert_eq(session.run.designs.size(), 1, "the design can be repeated")


func test_bag_slots() -> void:
	var bag := TownBag.new()
	var shield := _definition(&"shield_plain").goods
	var timber := _definition(&"bridge").goods
	for i in 3:
		bag.add(shield)
	bag.add(timber, 3)
	assert_eq(bag.used_slots(), TownBag.SLOTS)
	assert_true(bag.has_room_for(timber), "there's room on the second stack")
	assert_false(bag.has_room_for(timber, 2))
	bag.take(timber, 2)
	assert_eq(bag.count_of(timber), 1)
	assert_eq(bag.used_slots(), TownBag.SLOTS - 1)


func test_goods_come_back_in_the_morning() -> void:
	var market := _place(&"market")
	session.buy(market, 0)
	assert_eq(session.stock_left(market, 0), market.stock[0].each_morning - 1)
	session.advance(TownClock.next_morning(session.run.minutes) - session.run.minutes)
	assert_eq(session.day(), 2)
	assert_eq(session.stock_left(market, 0), market.stock[0].each_morning)


func test_saving_keeps_everything() -> void:
	TownBot.new(session).play(2)
	assert_eq(TownSaves.write(session.run, SAVE), OK)
	var loaded := TownSaves.read(SAVE)
	assert_not_null(loaded)
	var again := TownSession.new(TOWN, loaded)
	assert_eq(loaded.summary(), session.run.summary())
	assert_eq(loaded.stock, session.run.stock)
	assert_eq(loaded.shapes, session.run.shapes, "shapes are still the game's own")
	assert_eq(loaded.requests.size(), session.run.requests.size())
	assert_has(TOWN.requests, loaded.requests[0].definition)
	assert_eq(again.day(), session.day())
	# Both go on the same way
	session.advance(TownClock.DAY)
	again.advance(TownClock.DAY)
	assert_eq(
		again.run.requests.map(func(r: TownRequest) -> StringName: return r.definition.id),
		session.run.requests.map(func(r: TownRequest) -> StringName: return r.definition.id)
	)


func test_a_bot_can_buy_the_house() -> void:
	for luck in [2, 3]:
		var run := TownSession.new(TOWN, null, luck)
		assert_true(TownBot.new(run).play(DAYS_TO_WIN), "run %d" % luck)
		assert_true(run.has_house())


func test_the_clock_moves_ten_minutes_at_a_time() -> void:
	assert_eq(TownClock.clock_text(489.9), "8:00")
	assert_eq(TownClock.clock_text(490.0), "8:10")
	assert_eq(TownClock.clock_text(TownClock.DAY + 59.0, RestPanel.TICK), "0:00")


func test_the_sidebar_gives_its_space_to_the_map() -> void:
	var screen := _open_screen()
	assert_false(screen.is_sidebar_open())
	var wide := screen._map.size.x
	screen._sidebar_out = 1.0
	assert_true(screen.is_sidebar_open())
	assert_almost_eq(screen._map.size.x, wide - TownScreen.SIDEBAR_WIDTH, 1.0)


func test_the_map_shows_no_edges_and_points_match() -> void:
	var screen := _open_screen()
	var map := screen._map
	for by: Vector2 in [Vector2.ZERO, Vector2(9999, 9999), Vector2(-9999, -9999)]:
		map.pan(by)
		assert_true(map._map_rect().grow(0.5).encloses(Rect2(Vector2.ZERO, map.size)))
		var point := map.map_point(map.global_position + Vector2(200, 300))
		assert_almost_eq(map.to_screen(point), Vector2(200, 300), Vector2(0.1, 0.1))


func test_arriving_opens_nothing_until_clicked() -> void:
	var screen := _open_screen()
	var market := _place(&"market")
	screen._on_picked_thing(market)
	assert_true(screen.session.travel.is_walking())
	for i in 100:
		if screen.session.travel.is_walking():
			screen._process(0.1)
	assert_true(screen.session.is_at(market.position))
	assert_null(screen._open_panel)
	screen._on_picked_thing(market)
	assert_eq(screen._open_panel, screen._place_panel)
	assert_eq(screen._place_panel.place, market)


func test_the_grid_stays_as_it_was_set() -> void:
	var screen := _open_screen()
	assert_false(screen._map.shows_grid)
	screen._on_grid_toggled()
	screen._walk_to(_place(&"market").position)
	assert_true(screen._map.shows_grid)
	screen._on_stopped()
	assert_true(screen._map.shows_grid)


func _open_screen() -> TownScreen:
	var screen: TownScreen = SCENE.instantiate()
	screen.saves_progress = false
	add_child_autofree(screen)
	screen._close_panel()
	return screen


func _walk_to(point: Vector2) -> void:
	session.travel.start_walking(session.travel.plan_route(point))
	while session.travel.is_walking():
		session.travel.walk(5.0)


func _finish(definition: RequestDefinition) -> void:
	var request := _ask(definition)
	session.requests.agree_to(request)
	session.run.bag.add(definition.goods, definition.count)
	session.requests.hand_over(request)


func _ask(definition: RequestDefinition) -> TownRequest:
	var request := TownRequest.new()
	request.definition = definition
	session.run.requests.append(request)
	return request


func _definition(id: StringName) -> RequestDefinition:
	for definition in TOWN.requests:
		if definition.id == id:
			return definition
	return null


func _place(id: StringName) -> PlaceDefinition:
	for place in TOWN.places:
		if place.id == id:
			return place
	return null


func _goods_of(reagent: ReagentDefinition) -> GoodsDefinition:
	for place in TOWN.places:
		for line in place.stock:
			if line.goods.reagent == reagent:
				return line.goods
	return null


func test_music_goes_on_to_the_next_song() -> void:
	var screen := _open_screen()
	var music := screen._music
	assert_eq(music.tracks.size(), 5)
	for track in music.tracks:
		assert_not_null(track.stream, track.title)
		assert_false(track.author.is_empty(), track.title)
	music.silence_seconds = 0.0
	var first := music.current()
	music._player.finished.emit()
	await wait_seconds(0.2)
	assert_ne(music.current(), first)
	assert_eq(music._player.current_stream(), music.current().stream)
	music.set_on(false)
	assert_null(music._player.current_stream())
