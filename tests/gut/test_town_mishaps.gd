extends GutTest

## Things that went wrong in the town when something happened at just the wrong moment

const TOWN := preload("res://town/content/town.tres")

var _stage: TownStage
var _screen: TownScreen


func before_each() -> void:
	TownStage.use_default_settings()
	_stage = TownStage.create(self)
	_screen = _stage.screen


func after_all() -> void:
	TownStage.restore_settings()


func _spots() -> Array[MapSpot]:
	var out: Array[MapSpot] = []
	out.append_array(TOWN.places)
	out.append_array(TOWN.quests)
	out.append_array(TOWN.stalls)
	return out


func _click_twice(at: Vector2) -> void:
	_stage.click(at)
	await wait_process_frames(2)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.pressed = true
	event.double_click = true
	event.position = at
	event.global_position = at
	_stage.push_input(event, true)
	_stage.mouse_button(MOUSE_BUTTON_LEFT, false)
	await wait_process_frames(1)


## Routes used to clip corners of the river, and stopping there left no way to go
func test_every_step_of_every_walk_can_be_walked_on_from() -> void:
	var session := TownSession.new(TOWN, null, 1)
	var bad := 0
	for from in _spots():
		for to in _spots():
			session.run.position = session.travel.paths.nearest_ground(from.position)
			var route := session.route_to(to)
			if route == null:
				continue
			var time := 0.0
			while time < route.total_minutes():
				var at := session.travel.paths.nearest_ground(route.at(time))
				bad += int(at.distance_to(route.at(time)) > 0.6)
				time += 0.1
	assert_eq(bad, 0)


func test_a_save_that_stopped_in_the_river_gets_out() -> void:
	var run := TownSession.new(TOWN, null, 1).run
	run.position = Vector2(1135.049, 1319.983)
	var session := TownSession.new(TOWN, run)
	assert_true(session.travel.can_reach(run.position))
	assert_not_null(session.route_to(TOWN.places[0]))


func test_closing_with_a_double_click_does_not_walk_off() -> void:
	_stage.use(TOWN.places[0])
	await wait_seconds(0.3)
	var back := _stage.button("Back to the map").get_global_rect().get_center()
	await _click_twice(back)
	assert_null(_screen._open_panel)
	assert_false(_screen.session.travel.is_walking())


func test_the_bag_shows_what_was_thrown_away_during_a_walk() -> void:
	var session := _screen.session
	session.run.bag.contents.clear()
	session.run.bag.add(_stage.goods("ruby"), 3)
	session.changed.emit()
	_screen._hud.open(HudView.Part.BAG)
	await wait_process_frames(2)
	session.travel.start_walking(session.route_to(TOWN.places[-1]))
	_screen._hud.ledger.throw_away(session.run.bag.contents[0], 3)
	assert_string_contains(_screen._sidebar._bag._title.text, "0 of 8")


func test_the_view_goes_along_with_a_walk_that_starts_while_it_moves() -> void:
	Settings.interface.walks_with_keys = false
	_stage.hold_key(KEY_RIGHT, true)
	await wait_seconds(0.3)
	_stage.hold_key(KEY_RIGHT, false)
	await wait_process_frames(2)
	_screen._on_picked_thing(TOWN.places[-1])
	await wait_process_frames(3)
	assert_true(_screen._map.is_following())


func test_letting_go_during_a_pause_lets_go_of_the_map() -> void:
	_stage.move_mouse(Vector2(600, 500))
	_stage.mouse_button(MOUSE_BUTTON_LEFT, true)
	_stage.move_mouse(Vector2(650, 500))
	get_tree().paused = true
	_stage.mouse_button(MOUSE_BUTTON_LEFT, false)
	get_tree().paused = false
	var before := _screen._map._looking_at
	_stage.move_mouse(Vector2(900, 500))
	assert_eq(_screen._map._looking_at, before)
