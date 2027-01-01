class_name KeyRing
extends Control

## Lets the arrow keys and Enter work any panel of buttons: a gold ring moves from button to
## button, and Enter presses the one it's on. It shows up with the first arrow key and goes away
## when the mouse moves. It needs nothing from the panels, not even that they keep their buttons.

const GROW := 5.0
const WIDTH := 3.0
const CORNER := 12
## How quickly the ring catches up with where it should be
const CATCHING_UP := 26.0
## How much being off to the side counts against a button in the direction of an arrow
const SIDEWAYS := 2.5
const DIRECTIONS: Dictionary[Key, Vector2] = {
	KEY_LEFT: Vector2.LEFT,
	KEY_RIGHT: Vector2.RIGHT,
	KEY_UP: Vector2.UP,
	KEY_DOWN: Vector2.DOWN,
	KEY_A: Vector2.LEFT,
	KEY_D: Vector2.RIGHT,
	KEY_W: Vector2.UP,
	KEY_S: Vector2.DOWN,
}
const PRESS_KEYS: Array[Key] = [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_E]

## The panel whose buttons can be reached, or null for none
var target: Control:
	set(value):
		if value == target:
			return
		target = value
		_on = null
		_last = Rect2()
		hide()

## What the ring is on
var _on: Control
## Where the ring was last, to find the nearest button when its own has gone
var _last := Rect2()
var _style := StyleBoxFlat.new()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_style.draw_center = false
	_style.border_color = CandlelitStyles.BRIGHT_GOLD
	_style.set_border_width_all(int(WIDTH))
	_style.set_corner_radius_all(CORNER)
	_style.shadow_color = Color(CandlelitStyles.INK, 0.7)
	_style.shadow_size = 3
	hide()


func _input(event: InputEvent) -> void:
	# The mouse takes over as soon as it's used
	var motion := event as InputEventMouseMotion
	if visible and (event is InputEventMouseButton or motion != null and motion.relative != Vector2.ZERO):
		hide()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if target == null or not key.pressed or not target.is_visible_in_tree():
		return
	if DIRECTIONS.has(key.keycode):
		if not visible:
			begin()
		else:
			move(DIRECTIONS[key.keycode])
		get_viewport().set_input_as_handled()
	elif key.keycode in PRESS_KEYS and not key.echo:
		if visible:
			press()
		else:
			begin()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not visible:
		return
	if target == null or not target.is_visible_in_tree():
		hide()
		return
	if not _can_use(_on):
		_go_to(_nearest())
	var to := _place_of(_on)
	var part := 1.0 - exp(-CATCHING_UP * delta)
	if not Settings.interface.eases_panels:
		part = 1.0
	_last = Rect2(_last.position.lerp(to.position, part), _last.size.lerp(to.size, part))
	queue_redraw()


func _draw() -> void:
	var here := get_global_transform().affine_inverse()
	draw_style_box(_style, Rect2(here * _last.position, _last.size).grow(GROW))


## Shows the ring on the main button of the panel, which is the gold one if there is one
func begin() -> void:
	var options := _options()
	if options.is_empty():
		return
	var first := options[0]
	for option in options:
		if option.theme_type_variation == CandlelitStyles.GOLD_BUTTON:
			first = option
			break
	_go_to(first)
	_last = _place_of(first)
	show()


## Goes to the next button in a direction. On a slider, sideways moves the slider.
func move(way: Vector2) -> void:
	var slider := _on as Slider
	if slider != null and way.y == 0.0:
		slider.value += way.x * slider.step
		return
	var from := _place_of(_on)
	var best: Control = null
	var least := INF
	for option in _options():
		var gap := _gap(from, _place_of(option), way)
		if option != _on and gap < least:
			least = gap
			best = option
	if best != null:
		_go_to(best)


func press() -> void:
	var button := _on as BaseButton
	if not _can_use(button):
		return
	if button.toggle_mode:
		button.button_pressed = not button.button_pressed
	button.pressed.emit()


func current() -> Control:
	return _on if visible else null


func _go_to(option: Control) -> void:
	if option == null:
		hide()
		return
	_on = option
	var above := option.get_parent()
	while above != null and above != target:
		if above is ScrollContainer:
			(above as ScrollContainer).ensure_control_visible(option)
		above = above.get_parent()


## How far a button is in a direction, or INF if it isn't that way
func _gap(from: Rect2, to: Rect2, way: Vector2) -> float:
	var between := to.get_center() - from.get_center()
	var ahead := between.dot(way)
	# Things that overlap sideways count as straight ahead, however wide they are
	var across := Vector2(absf(way.y), absf(way.x))
	var aside := absf(between.dot(across)) - (from.size + to.size).dot(across) / 2.0
	if ahead < 4.0 or (aside < 0.0 and absf(between.dot(across)) > ahead * 40.0):
		return INF
	return ahead + maxf(aside, 0.0) * SIDEWAYS + absf(between.dot(across)) * 0.05


func _nearest() -> Control:
	var best: Control = null
	var least := INF
	for option in _options():
		var gap := _place_of(option).get_center().distance_to(_last.get_center())
		if gap < least:
			least = gap
			best = option
	return best


func _options() -> Array[Control]:
	var out: Array[Control] = []
	if target != null:
		for child: Control in target.find_children("*", "Control", true, false):
			if (child is BaseButton or child is Slider) and _can_use(child):
				out.append(child)
	return out


func _can_use(option: Control) -> bool:
	if not is_instance_valid(option) or not option.is_visible_in_tree():
		return false
	return not (option is BaseButton and (option as BaseButton).disabled)


func _place_of(option: Control) -> Rect2:
	return option.get_global_rect()
