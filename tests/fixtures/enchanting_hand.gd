class_name EnchantingHand
extends RefCounted

## Plays the enchanting screen in tests the way a person does: real mouse and key events, sent
## through the viewport

var screen: EnchantingScreen

var _at := Vector2.ZERO
var _held := 0


func _init(new_screen: EnchantingScreen) -> void:
	screen = new_screen


## Where a point of the binding, in threads, is on the screen
func place(point: Vector2) -> Vector2:
	var view := screen.parts.view
	return view.global_position + view.from_threads(point)


func node(cell: Vector2i) -> Vector2:
	return place(Binding.to_point(cell))


func move(to: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = to
	event.global_position = to
	event.relative = to - _at
	event.button_mask = _held
	_at = to
	screen.get_viewport().push_input(event, true)


func press(index: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	_held |= 1 << (index - 1)
	_button(index, true)


func release(index: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	_held &= ~(1 << (index - 1))
	_button(index, false)


func click(at: Vector2, index: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	move(at)
	press(index)
	release(index)


func press_button(button: Button) -> void:
	click(button.get_global_rect().get_center())


## Drags through some points, given in threads, in one go
func drag(points: Array[Vector2]) -> void:
	move(place(points[0]))
	press()
	for point in points.slice(1):
		move(place(point))
	release()


func drag_cells(cells: Array[Vector2i]) -> void:
	var points: Array[Vector2] = []
	for cell in cells:
		points.append(Binding.to_point(cell))
	drag(points)


func draw(p: PlacedEnchantment) -> void:
	for t in p.threads():
		drag_cells(Binding.thread_ends(t))


func key(code: Key, ctrl: bool = false, shift: bool = false) -> void:
	for is_down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = is_down
		event.ctrl_pressed = ctrl
		event.shift_pressed = shift
		screen.get_viewport().push_input(event, true)


func _button(index: MouseButton, is_down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = _at
	event.global_position = _at
	event.button_index = index
	event.pressed = is_down
	event.button_mask = _held
	screen.get_viewport().push_input(event, true)
