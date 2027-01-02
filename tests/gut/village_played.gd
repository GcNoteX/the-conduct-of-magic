class_name VillagePlayed
extends GutTest

## For tests that play the village opening with the mouse and the keys, the way a player would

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


## Takes something to a point in the picture and lets go
func _drag(thing: VillageThing, to: Vector2) -> void:
	_press(_middle(thing))
	var end := screen.current_stage().get_global_transform_with_canvas() * to
	_move(end)
	_release(end)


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
