extends GutTest

## What makes the town easy to play: closing things, buying several, the keys, zooming, hurrying
## and remembering. Everything here was once a pain found by playing with simulated input.

const TOWN := preload("res://town/content/town.tres")

var stage: TownStage
var screen: TownScreen


func before_each() -> void:
	TownStage.use_default_settings()
	stage = TownStage.create(self)
	screen = stage.screen


func after_all() -> void:
	TownStage.restore_settings()


func test_choices_are_saved_and_bad_ones_ignored() -> void:
	var wishes := Settings.interface
	wishes.hud = InterfacePreferences.Hud.KEEPSAKES
	wishes.walks_with_keys = true
	wishes.buy_count = 5
	var file := ConfigFile.new()
	assert_eq(file.load(TownStage.SETTINGS_FILE), OK)
	var fresh := InterfacePreferences.new()
	fresh.read(file)
	for key in InterfacePreferences.SAVED:
		assert_eq(fresh.get(key), wishes.get(key), key)
	file.set_value(InterfacePreferences.SECTION, "hud", 99)
	file.set_value(InterfacePreferences.SECTION, "walks_with_keys", "yes")
	fresh.read(file)
	assert_eq(fresh.hud, InterfacePreferences.Hud.size() - 1 as InterfacePreferences.Hud)
	assert_false(fresh.walks_with_keys)


func test_the_text_size_reaches_the_town() -> void:
	var before := screen.theme.default_font_size
	Settings.set_text_scale(1.3)
	assert_gt(screen.theme.default_font_size, before)


func test_escape_closes_the_top_thing() -> void:
	stage.use(stage.place(&"market"))
	stage.press_key(KEY_ESCAPE)
	assert_null(screen._open_panel, "a panel")
	stage.press_key(KEY_TAB)
	assert_eq(screen._hud.part(), HudView.Part.BAG)
	stage.press_key(KEY_L)
	stage.press_key(KEY_ESCAPE)
	assert_true(PanelEaser.is_leaving(screen._comfort.list), "the list before the drawer")
	assert_eq(screen._hud.part(), HudView.Part.BAG)
	stage.press_key(KEY_ESCAPE)
	assert_eq(screen._hud.part(), HudView.Part.NONE, "the drawer")
	stage.press_key(KEY_M)
	assert_true(screen._map.shows_whole)
	stage.press_key(KEY_ESCAPE)
	assert_false(screen._map.shows_whole, "the whole map")
	stage.press_key(KEY_ESCAPE)
	assert_eq(screen._open_panel, screen._notice, "then it offers a way out")
	stage.press_key(KEY_ESCAPE)
	assert_null(screen._open_panel)


func test_escape_leaves_the_stall_the_rest_and_enchanting() -> void:
	stage.use(TOWN.stalls[0])
	stage.press_key(KEY_ESCAPE)
	assert_false(screen._stall.visible)
	screen.session.run.energy = 20.0
	screen._on_rest_wanted()
	screen._rest_panel._toggle()
	stage.press_key(KEY_ESCAPE)
	assert_false(screen._rest_panel.is_asleep())
	assert_null(screen._open_panel)
	screen.session.run.bag.add(stage.goods("iron_ring"))
	screen._on_enchant_wanted(screen.session.run.bag.contents[0])
	stage.press_key(KEY_ESCAPE)
	assert_false(screen._enchanting.visible)
	assert_true(screen._cursor.enabled)


func test_a_closing_panel_is_not_in_the_way() -> void:
	stage.use(stage.place(&"market"))
	screen._close_panel()
	assert_true(screen._cursor.enabled)
	assert_eq(
		screen._place_panel.mouse_behavior_recursive, Control.MOUSE_BEHAVIOR_DISABLED, "fading"
	)
	stage.use(stage.place(&"market"))
	assert_true(screen._place_panel.visible)
	await wait_seconds(0.4)
	assert_true(screen._place_panel.visible, "opening again isn't undone by the old fading")
	assert_almost_eq(screen._place_panel.modulate.a, 1.0, 0.01)
	screen._close_panel()
	await wait_seconds(0.4)
	assert_false(screen._place_panel.visible)


func test_the_wheel_over_a_drawer_leaves_the_map_alone() -> void:
	screen._hud.open(HudView.Part.BAG)
	await wait_seconds(0.4)
	stage.move_mouse(Vector2(1700, 500))
	stage.wheel(1)
	assert_eq(screen._map.zoomed_out(), 0.0)
	stage.move_mouse(Vector2(600, 500))
	stage.wheel(1)
	assert_gt(screen._map.zoomed_out(), 0.0)


func test_the_wheel_zooms_to_the_mouse() -> void:
	var map := screen._map
	# Far from the edges of the town, which the view stops at
	map._looking_at = TOWN.terrain.size / 2.0
	map._is_following = false
	var at := Vector2(1060, 600)
	var spot := map.map_point(at)
	map.zoom_by(2, at)
	await wait_seconds(0.4)
	assert_almost_eq(map.map_point(at), spot, Vector2.ONE * 0.5)
	assert_false(map.shows_whole, "there are steps in between")
	map.zoom_by(9, at)
	assert_true(map.shows_whole)
	map.zoom_by(-9, at)
	await wait_seconds(0.4)
	assert_false(map.shows_whole)
	assert_almost_eq(map.map_point(at), spot, Vector2.ONE * 0.5)


func test_a_double_click_does_one_thing() -> void:
	var stall := stage.open_stall(TOWN.stalls[0].visitors[0])
	await stage.outlast_guards()
	stage.button("I don’t have that", screen._stall).pressed.emit()
	assert_eq(stall.phase, StallSession.Phase.LEAVING)
	stage.button("Wait for somebody else", screen._stall).pressed.emit()
	assert_eq(stall.phase, StallSession.Phase.LEAVING, "the visitor isn't sent off by mistake")
	await stage.outlast_guards()
	stage.button("Wait for somebody else", screen._stall).pressed.emit()
	assert_eq(stall.phase, StallSession.Phase.WAITING)
	screen._on_packed_up()
	screen.session.run.energy = 20.0
	screen._on_rest_wanted()
	screen._rest_panel._toggle()
	screen._rest_panel._toggle()
	assert_true(screen._rest_panel.is_asleep(), "falling asleep doesn't wake up at once")


func test_falling_asleep_leaves_the_sheet_as_it_is() -> void:
	screen.session.run.energy = 20.0
	screen._on_rest_wanted()
	await wait_process_frames(3)
	var before := screen._rest_panel.get_global_rect()
	screen._rest_panel._toggle()
	await wait_process_frames(3)
	assert_eq(screen._rest_panel.get_global_rect(), before)


func test_buying_several_at_once_keeps_to_the_rules() -> void:
	var session := screen.session
	var market := stage.place(&"market")
	var ruby := _line(market, &"ruby")
	var ring := _line(market, &"iron_ring")
	session.run.gold = 1000
	assert_eq(Shopping.buy(session, market, ruby, 5), 5)
	assert_eq(session.run.gold, 1000 - 5 * market.stock[ruby].price)
	var left := session.stock_left(market, ruby)
	assert_eq(Shopping.buy(session, market, ruby, Shopping.AS_MANY_AS_POSSIBLE), left)
	session.run.gold = market.stock[ring].price * 2 + 1
	assert_eq(Shopping.buy(session, market, ring, 5), 2, "stops when the gold runs out")
	assert_eq(Shopping.buy(session, market, ring, 5), 0)
	session.run.gold = 1000
	while session.run.bag.has_room_for(stage.goods("iron_dagger")):
		session.run.bag.add(stage.goods("iron_dagger"))
	assert_eq(Shopping.buy(session, market, ring, 5), 0, "stops when the bag is full")


func test_nothing_moves_while_buying() -> void:
	screen.session.run.gold = 500
	stage.use(stage.place(&"market"))
	await wait_process_frames(3)
	var panel := screen._place_panel
	var slips := panel._slips.duplicate()
	var before := panel.get_global_rect()
	var places := slips.map(func(s: StockSlip) -> Rect2: return s._buy.get_global_rect())
	for count: int in [1, 5, Shopping.AS_MANY_AS_POSSIBLE]:
		panel._choose_count(count)
		for slip: StockSlip in slips:
			slip._on_pressed()
			await wait_process_frames(2)
			assert_eq(panel.get_global_rect(), before)
			assert_eq(
				slips.map(func(s: StockSlip) -> Rect2: return s._buy.get_global_rect()), places
			)
	assert_eq(panel._slips, slips, "the same slips are still there")


func test_sorting_and_filtering_leave_the_bag_as_it_was_packed() -> void:
	var bag := screen.session.run.bag
	bag.add(stage.goods("ruby"), 3)
	var ring := stage.give("iron_ring", "mending")
	bag.add(stage.goods("iron_dagger"))
	var packed := bag.contents.duplicate()
	var ledger := screen._hud.ledger
	assert_eq(ledger.items(), packed)
	Settings.interface.bag_order = InterfacePreferences.BagOrder.WORTH
	assert_eq(ledger.items()[0], ring)
	Settings.interface.bag_order = InterfacePreferences.BagOrder.KIND
	assert_eq(ledger.items()[-1].goods, stage.goods("ruby"))
	assert_eq(bag.contents, packed)
	Settings.interface.bag_filter = InterfacePreferences.BagFilter.ENCHANTED
	assert_eq(ledger.items().filter(ledger.is_shown), [ring])
	Settings.interface.bag_filter = InterfacePreferences.BagFilter.MATERIALS
	assert_eq(ledger.items().filter(ledger.is_shown).size(), 1)


func test_throwing_away_asks_first() -> void:
	var run := screen.session.run
	run.bag.add(stage.goods("ruby"), 3)
	screen.session.changed.emit()
	screen._hud.open(HudView.Part.BAG)
	await wait_process_frames(2)
	screen._hud.ledger.pick(run.bag.contents[0])
	stage.button("Throw away").pressed.emit()
	assert_eq(run.bag.contents[0].count, 3)
	stage.button("All 3").pressed.emit()
	assert_eq(run.bag.contents[0].count, 3, "a double click doesn't answer")
	await stage.outlast_guards()
	stage.button("One").pressed.emit()
	assert_eq(run.bag.contents[0].count, 2)


func test_gold_counts_to_its_new_value() -> void:
	var label := CountingLabel.new()
	stage.add_child(label)
	label.set_number(60)
	assert_eq(label.text, "60")
	label.count_to(1060)
	assert_eq(label.shown_number(), 60)
	await wait_seconds(0.2)
	assert_between(label.shown_number(), 61, 1059)
	await wait_seconds(0.5)
	assert_eq(label.text, "1,060")


func test_the_house_is_won_once() -> void:
	screen.session.run.gold = 5000
	var house: PlaceDefinition = null
	for place in TOWN.places:
		if place.house_price > 0:
			house = place
	stage.use(house)
	screen.session.buy_house(house)
	await wait_process_frames(2)
	assert_eq(screen._open_panel, screen._notice)
	screen._close_panel()
	stage.use(house)
	await wait_process_frames(2)
	assert_eq(screen._open_panel, screen._place_panel, "looking at it again is just that")


func test_walking_with_the_arrow_keys() -> void:
	var run := screen.session.run
	var start := run.position
	stage.hold_key(KEY_LEFT, true)
	_play(0.5)
	assert_eq(run.position, start, "they move the map unless the player wants to walk")
	assert_ne(screen._map._looking_at, start)
	stage.hold_key(KEY_LEFT, false)
	Settings.interface.walks_with_keys = true
	stage.hold_key(KEY_LEFT, true)
	var minutes := run.minutes
	_play(1.0)
	assert_lt(run.position.x, start.x - 20.0)
	assert_false(screen._map.shows_route)
	assert_almost_eq(
		TownTravel.FULL_ENERGY - run.energy,
		screen.session.travel.energy_for(run.minutes - minutes),
		0.1,
		"it costs what any walk costs"
	)
	stage.hold_key(KEY_LEFT, false)
	_play(0.1)
	assert_false(screen.session.travel.is_walking())
	assert_true(screen._map.shows_route)
	for key: Key in [KEY_LEFT, KEY_UP, KEY_RIGHT, KEY_DOWN]:
		stage.hold_key(key, true)
		_play(6.0)
		stage.hold_key(key, false)
		assert_true(screen.session.travel.can_reach(run.position), "never through a wall")


func test_hurrying_only_changes_how_fast_it_looks() -> void:
	var market := stage.place(&"market")
	var results: Array[Array] = []
	for hurries: bool in [false, true]:
		screen.start(null)
		Settings.interface.hurries = hurries
		screen._on_picked_thing(market)
		var steps := 0
		while screen.session.travel.is_walking():
			screen._process(0.02)
			steps += 1
		results.append([steps, screen.session.run.minutes, screen.session.run.energy])
	assert_lt(results[1][0], results[0][0] / 2)
	assert_almost_eq(results[1][1], results[0][1], 0.01)
	assert_almost_eq(results[1][2], results[0][2], 0.01)


func test_the_list_walks_by_name() -> void:
	stage.press_key(KEY_L)
	var list := screen._comfort.list
	var rows := list._rows.get_children()
	assert_eq(rows.size(), screen.session.places().size() + TOWN.stalls.size())
	var button := stage.button("Library", list)
	button.pressed.emit()
	assert_true(screen.session.travel.is_walking())
	assert_almost_eq(
		screen.session.travel.route.end(), stage.place(&"library").position, Vector2.ONE
	)


func test_a_morning_with_only_the_keyboard() -> void:
	screen.session.run.gold = 100
	stage.use(stage.place(&"market"))
	screen._close_panel()
	stage.press_key(KEY_E)
	assert_eq(screen._open_panel, screen._place_panel, "E uses what the player stands at")
	await stage.outlast_guards()
	var ring := screen._comfort.ring
	stage.press_key(KEY_DOWN)
	assert_not_null(ring.current())
	for i in 6:
		if ring.current() == screen._place_panel._slips[0]._buy:
			break
		stage.press_key(KEY_DOWN)
		stage.press_key(KEY_LEFT)
	var bag := screen.session.run.bag
	stage.press_key(KEY_ENTER)
	await wait_process_frames(2)
	assert_eq(bag.contents.size(), 1)
	stage.press_key(KEY_ENTER)
	assert_eq(bag.contents.size(), 2, "the ring is still there for another")
	stage.press_key(KEY_ESCAPE)
	assert_null(screen._open_panel)


func test_the_town_opens_as_it_was_left() -> void:
	screen._comfort.remember()
	screen._hud.open(HudView.Part.BAG)
	screen._map.shows_grid = true
	screen._map.set_zoomed_out(0.5)
	screen._comfort._note_down()
	var again := TownStage.create(self).screen
	assert_false(again.is_sidebar_open(), "tests and new screens don't remember by themselves")
	again._comfort.remember()
	assert_eq(again._hud.part(), HudView.Part.BAG)
	assert_true(again._map.shows_grid)
	assert_almost_eq(again._map.zoomed_out(), 0.5, 0.001)
	Settings.interface.remembers_open = false
	var plain := TownStage.create(self).screen
	plain._comfort.remember()
	assert_eq(plain._hud.part(), HudView.Part.NONE)


## Lets time pass on the map, in steps of a frame
func _play(seconds: float) -> void:
	for i in int(seconds * 60.0):
		screen._comfort._mover._process(1.0 / 60.0)
		screen._process(1.0 / 60.0)
		screen._map._process(1.0 / 60.0)


func _line(place: PlaceDefinition, id: StringName) -> int:
	for i in place.stock.size():
		if place.stock[i].goods.id == id:
			return i
	return -1
