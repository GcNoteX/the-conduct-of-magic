extends GutTest

## The village opening played with the mouse and the keys, the way a player would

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


func test_dragging_the_paper_to_the_cord_takes_the_job() -> void:
	await _wait_for_visitor()
	var order := session.visitor
	_drag(screen.shop.paper(), screen.shop.targets()[&"cord"])
	assert_eq(session.run.orders, [order])
	assert_null(screen.cursor.held)


func test_dragging_the_paper_back_turns_them_away() -> void:
	await _wait_for_visitor()
	_drag(screen.shop.paper(), screen.shop.targets()[&"person"])
	assert_eq(session.run.today.turned_away, 1)
	assert_eq(session.run.orders.size(), 0)


func test_letting_go_anywhere_else_changes_nothing() -> void:
	await _wait_for_visitor()
	var paper := screen.shop.paper()
	var home := paper.position
	_press(_middle(paper))
	_move(Vector2(60, 700))
	_release(Vector2(60, 700))
	assert_eq(paper.position, home)
	assert_true(session.is_deciding())


func test_one_click_picks_the_paper_up_and_the_next_gives_it() -> void:
	await _wait_for_visitor()
	var at := _middle(screen.shop.paper())
	_press(at)
	_release(at)
	assert_not_null(screen.cursor.held)
	_press(_middle(screen.shop.targets()[&"cord"]))
	_release(_middle(screen.shop.targets()[&"cord"]))
	assert_eq(session.run.orders.size(), 1)


func test_the_keys_alone_can_take_a_job() -> void:
	await _wait_for_visitor()
	for i in 20:
		if screen.cursor.held != null:
			break
		_act(&"ui_focus_next")
		if screen.cursor._hovered == screen.shop.paper():
			_act(&"ui_accept")
	assert_eq(screen.cursor.held, screen.shop.paper())
	_act(&"ui_accept")
	assert_eq(session.run.orders.size(), 1)


func test_work_is_opened_from_the_cord_and_handed_over() -> void:
	await _wait_for_visitor()
	session.take_order()
	var order := session.run.orders[0]
	var slip := _thing_with("Click to enchant")
	_click(slip)
	assert_true(screen.enchanting.visible)
	assert_false(screen.cursor.is_enabled)
	screen.enchanting.enchanted.emit(_design(order.shape))
	assert_false(screen.enchanting.visible)
	assert_true(order.is_finished())
	await _wait_for_visitor()
	assert_eq(session.visitor, order)
	_drag(_ready_item(order), screen.shop.targets()[&"person"])
	assert_eq(session.run.today.handed_over, 1)


func test_the_wrong_design_keeps_the_item_open() -> void:
	await _wait_for_visitor()
	session.take_order()
	screen.shop.wants_to_enchant.emit(session.run.orders[0])
	screen.enchanting.enchanted.emit(_design(screen.village.weapon_enchantments[0]))
	assert_true(screen.enchanting.visible)
	assert_false(session.run.orders[0].is_finished())


func test_closing_opens_the_village_and_sleeping_starts_day_two() -> void:
	await _to_evening()
	assert_not_null(screen.shop.page)
	_click(screen.shop.page)
	assert_eq(screen.current_stage(), screen.map)
	_click(_thing_with("The smith. Not open yet"))
	assert_eq(screen.current_stage(), screen.map, "the smith isn't open yet")
	_click(_thing_with("The peddler"))
	assert_eq(screen.current_stage(), screen.place)
	var gold := session.run.gold
	_click(_thing_with("Ruby"))
	assert_lt(session.run.gold, gold)
	_click(_thing_with("Back to the village"))
	_click(_thing_with("Go home and sleep"))
	assert_eq(screen.current_stage(), screen.shop)
	assert_eq(session.run.day, 2)
	await _wait_for_visitor()
	assert_not_null(screen.shop.paper())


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
	await _wait_for_visitor()
	screen.cursor.hold(screen.shop.paper())
	_act(&"ui_cancel", true)
	assert_null(screen.cursor.held)
	session.take_order()
	screen.shop.wants_to_enchant.emit(session.run.orders[0])
	screen.enchanting.step_back()
	assert_false(screen.enchanting.visible)
	assert_true(screen.cursor.is_enabled)


func _to_evening() -> void:
	while not session.can_close():
		await _wait_for_visitor()
		session.turn_away()
	screen.shop.refresh()
	_click(screen.shop.targets()[&"sign"])
	assert_false(session.is_shop_open())


func _wait_for_visitor() -> void:
	await wait_until(func() -> bool: return session.visitor != null, 20.0)
	await wait_seconds(0.1)
	# The paper is still sliding in for a moment
	await wait_seconds(1.0)


func _things() -> Array[VillageThing]:
	return screen.current_stage().things()


func _thing_with(hint: String) -> VillageThing:
	for thing in _things():
		if thing.hint.contains(hint):
			return thing
	fail_test("nothing says " + hint)
	return null


func _ready_item(order: ShopOrder) -> VillageThing:
	for thing in _things():
		if thing.has_meta(&"order") and thing.get_meta(&"order") == order:
			return thing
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


func _drag(thing: VillageThing, to: VillageThing) -> void:
	_press(_middle(thing))
	_move(_middle(to))
	_release(_middle(to))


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
