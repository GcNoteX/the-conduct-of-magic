extends GutTest

## The keys of the town: closing things, walking, hurrying, going somewhere by name, and doing
## a morning without the mouse

const TOWN := preload("res://town/content/town.tres")

var stage: TownStage
var screen: TownScreen


func before_each() -> void:
	TownStage.use_default_settings()
	stage = TownStage.create(self)
	screen = stage.screen


func after_all() -> void:
	TownStage.restore_settings()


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
	screen._on_picked_thing(stage.place(&"library"))
	stage.press_key(KEY_ESCAPE)
	assert_false(screen.session.travel.is_walking(), "then it stops a walk")
	assert_null(screen._open_panel)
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


## Lets time pass on the map, in steps of a frame
func _play(seconds: float) -> void:
	for i in int(seconds * 60.0):
		screen._comfort._mover._process(1.0 / 60.0)
		screen._process(1.0 / 60.0)
		screen._map._process(1.0 / 60.0)
