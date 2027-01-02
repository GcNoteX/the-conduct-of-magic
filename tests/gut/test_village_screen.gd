extends GutTest

## The village opening played with the mouse and the keys, the way a player would

const WAIT := 20.0

var screen: VillageScreen
var session: VillageSession:
	get:
		return screen.session


func before_each() -> void:
	screen = (load("res://village/village.tscn") as PackedScene).instantiate()
	screen.saves_progress = false
	add_child_autofree(screen)
	screen.start(null, 7)
	Engine.time_scale = 8.0


func after_each() -> void:
	Engine.time_scale = 1.0


func test_the_card_opens_the_inspecting_table() -> void:
	var visitor := await _somebody()
	await _inspect()
	assert_eq(screen.current_stage(), screen.inspecting)
	assert_eq(screen.inspecting.visitor, visitor)
	_click(_thing_with("They keep waiting"))
	assert_eq(screen.current_stage(), screen.shop)
	assert_has(session.run.inside, visitor)


func test_the_bell_sends_them_away() -> void:
	var visitor := await _somebody()
	_click(_thing_with("Ring to say no"))
	await wait_until(func() -> bool: return visitor not in session.run.inside, WAIT)
	assert_eq(session.run.today.turned_away, 1)
	assert_null(screen.shop.walker_of(visitor))
	assert_null(screen.shop.served())


func test_the_bell_works_while_inspecting_too() -> void:
	var visitor := await _somebody()
	await _inspect()
	_click(_thing_with("Ring to say no"))
	assert_eq(screen.current_stage(), screen.shop)
	assert_does_not_have(session.run.inside, visitor)


func test_from_the_counter_to_the_circle_and_back() -> void:
	var visitor := await _somebody()
	_click(_thing_with("Take it"))
	await wait_until(func() -> bool: return session.run.job == visitor, WAIT)
	assert_eq(session.run.job, visitor)
	_click(screen.shop.circle())
	await wait_until(func() -> bool: return screen.enchanting.visible, WAIT)
	assert_false(screen.cursor.is_enabled)
	screen.enchanting.enchanted.emit(_design(visitor.shape))
	assert_false(screen.enchanting.visible)
	assert_true(visitor.is_finished())
	_click(screen.shop.counter())
	await wait_until(func() -> bool: return session.run.job == null, WAIT)
	assert_eq(session.run.today.handed_over, 1)


func test_people_are_served_one_after_another() -> void:
	var first := await _somebody()
	await wait_until(func() -> bool: return session.run.inside.size() > 1, WAIT)
	var second := session.run.inside[1]
	assert_eq(screen.shop.served(), first)
	_click(screen.shop.walker_of(second))
	await wait_seconds(1.0)
	assert_eq(screen.shop.served(), first, "the second waits their turn")
	session.turn_away(first)
	await wait_until(func() -> bool: return screen.shop.served() == second, WAIT)
	assert_eq(screen.shop.served(), second)


func test_what_they_do_not_bring_comes_from_the_shelf() -> void:
	await _somebody()
	var visitor := screen.shop.served()
	visitor.brings_item = false
	screen.shop.refresh()
	assert_false(_things().any(func(t: VillageThing) -> bool: return t.hint == "Take it to do it"))
	_thing_with("The smith does")
	session.run.items[visitor.goods.id] = 1
	screen.shop.refresh()
	_click(_thing_with("Take %s for" % visitor.goods.counted(1)))
	await wait_until(func() -> bool: return session.run.job == visitor, WAIT)
	assert_eq(session.run.job, visitor)


func test_somebody_who_left_is_not_answered() -> void:
	var visitor := await _somebody()
	_click(_thing_with("Ring to say no"))
	session.wait(screen.village.patience_seconds)
	await wait_until(func() -> bool: return not screen.shop.player.is_walking(), WAIT)
	assert_does_not_have(session.run.inside, visitor)
	assert_eq(session.run.today.turned_away, 0)


func test_candles_stand_still_while_inspecting_and_enchanting() -> void:
	var visitor := await _somebody()
	await _inspect()
	var left := visitor.patience
	await wait_seconds(1.0)
	assert_eq(visitor.patience, left)
	_click(_thing_with("Take it"))
	screen.shop.wants_to_enchant.emit()
	left = visitor.patience
	await wait_seconds(1.0)
	assert_eq(visitor.patience, left)
	screen.enchanting.step_back()
	await wait_seconds(1.0)
	assert_lt(visitor.patience, left)


func test_the_keys_alone_can_take_it() -> void:
	var visitor := await _somebody()
	await _choose(_thing_with("Look closer"))
	await wait_until(func() -> bool: return screen.inspecting.visible, WAIT)
	await _choose(_thing_with("Take it"))
	assert_eq(session.run.job, visitor)


func test_the_wrong_design_keeps_the_item_open() -> void:
	var visitor := await _somebody()
	session.take(visitor)
	screen.shop.wants_to_enchant.emit()
	screen.enchanting.enchanted.emit(_design(screen.village.weapon_enchantments[0]))
	assert_true(screen.enchanting.visible)
	assert_false(visitor.is_finished())


func test_clicking_the_floor_walks_there_instead() -> void:
	await _somebody()
	_click(_thing_with("Look closer"))
	var to := Vector2(1300, 960)
	_press(screen.shop.get_global_transform_with_canvas() * to)
	await wait_until(func() -> bool: return not screen.shop.player.is_walking(), WAIT)
	assert_almost_eq(screen.shop.player.foot(), to, Vector2.ONE * 30.0)
	assert_eq(screen.current_stage(), screen.shop)


func test_closing_opens_the_village_and_sleeping_starts_day_two() -> void:
	await _to_evening()
	assert_not_null(screen.shop.page)
	_click(screen.shop.page)
	assert_eq(screen.current_stage(), screen.map)
	screen.map.zoom_by(1)
	await wait_seconds(1.0)
	_click(_thing_with("The smith. Not open yet"))
	assert_false(screen.map.player.is_walking(), "the smith isn't open yet")
	_click(_thing_with("Go to the peddler"))
	await wait_until(func() -> bool: return screen.place.visible, WAIT)
	var gold := session.run.gold
	_click(_thing_with("Ruby"))
	assert_lt(session.run.gold, gold)
	_click(_thing_with("Back to the village"))
	_click(_thing_with("Go home and sleep"))
	await wait_until(func() -> bool: return screen.shop.visible, WAIT)
	assert_eq(session.run.day, 2)
	await _somebody()


func test_every_place_can_be_looked_at() -> void:
	await _to_evening()
	for place in screen.village.places:
		screen.map.wants_to_visit.emit(place)
		assert_eq(screen.place.place, place)
		assert_eq(
			(
				_things()
				. filter(func(t: VillageThing) -> bool: return t.hint.contains("You have"))
				. size()
			),
			place.stock.size()
		)


func test_everything_fits_any_screen() -> void:
	screen.set_anchors_preset(Control.PRESET_TOP_LEFT)
	for room: Vector2 in [Vector2(1280, 720), Vector2(2560, 1080), Vector2(1200, 1000)]:
		screen.size = room
		await wait_process_frames(1)
		var stage := screen.shop
		var seen := Rect2(stage.position, VillageStage.PAINTED * stage.scale)
		assert_true(Rect2(Vector2.ZERO, room).grow(1.0).encloses(seen), str(room))


func test_escape_steps_back_one_thing_at_a_time() -> void:
	var visitor := await _somebody()
	await _inspect()
	_act(&"ui_cancel", true)
	assert_eq(screen.current_stage(), screen.shop)
	session.take(visitor)
	screen.shop.wants_to_enchant.emit()
	screen.enchanting.step_back()
	assert_false(screen.enchanting.visible)
	assert_true(screen.cursor.is_enabled)


func _to_evening() -> void:
	while not session.can_close():
		session.let_in()
		session.turn_away(session.run.inside[0])
	_click(screen.shop.door())
	await wait_until(func() -> bool: return not session.is_shop_open(), WAIT)


## Waits for the first one to come to the counter
func _somebody() -> ShopOrder:
	await wait_until(func() -> bool: return screen.shop.served() != null, WAIT)
	return screen.shop.served()


func _inspect() -> void:
	_click(_thing_with("Look closer"))
	await wait_until(func() -> bool: return screen.inspecting.visible, WAIT)


## Goes to something with the keys, and picks it
func _choose(thing: VillageThing) -> void:
	for i in 30:
		_act(&"ui_focus_next")
		if screen.cursor._hovered == thing:
			_act(&"ui_accept")
			return
	fail_test("can't get to " + thing.hint)


func _things() -> Array[VillageThing]:
	return screen.current_stage().things()


func _thing_with(hint: String) -> VillageThing:
	for thing in _things():
		if thing.hint.contains(hint):
			return thing
	fail_test("nothing says " + hint)
	return null


func _design(shape: EnchantmentShape) -> EnchantingDesign:
	var wish := EnchantingWish.new()
	wish.wanted = [shape]
	var iron: EssenceDefinition = load("res://enchanting/content/essences/iron.tres")
	return DesignSolver.solve(iron, wish, session.bench.reagent_stock())


func _middle(thing: VillageThing) -> Vector2:
	return thing.get_global_transform_with_canvas() * (thing.size / 2.0)


func _click(thing: VillageThing) -> void:
	var at := _middle(thing)
	_press(at)
	_release(at)


func _press(at: Vector2) -> void:
	_move(at)
	_button(at, true)


func _release(at: Vector2) -> void:
	_button(at, false)


func _button(at: Vector2, is_pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = at
	event.pressed = is_pressed
	screen.cursor._unhandled_input(event)


func _move(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	screen.cursor._unhandled_input(event)


func _act(action: StringName, is_for_screen: bool = false) -> void:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	if is_for_screen:
		screen._unhandled_key_input(event)
	else:
		screen.cursor._unhandled_input(event)
