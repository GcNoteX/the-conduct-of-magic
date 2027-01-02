class_name VillageCursor
extends Node

## Decides what the mouse and the keys do in the shop and the village: what is under the mouse,
## what is picked, what is held and who gets it. Things can be dragged, or picked up with one
## click and given with the next. Tab and Enter do the same without a mouse.

signal picked_up(thing: VillageThing)
signal put_down

const DRAG_DISTANCE := 14.0
const HELD_LAYER := 10

var is_enabled := true:
	set(value):
		is_enabled = value
		if not value:
			let_go()
			_hover(null)

var stage: VillageStage:
	set(value):
		let_go()
		_hover(null)
		stage = value

var held: VillageThing
var _hovered: VillageThing
var _pressed: VillageThing
var _pressed_at := Vector2.ZERO
## Where the held thing goes back to
var _home := Vector2.ZERO
var _grip := Vector2.ZERO


func _unhandled_input(event: InputEvent) -> void:
	if not is_enabled or stage == null:
		return
	if event is InputEventMouseMotion:
		_move(event.position)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			get_viewport().set_input_as_handled()
			if event.pressed:
				_press(event.position)
			else:
				_release(event.position)
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and held != null:
			get_viewport().set_input_as_handled()
			let_go()
	elif event.is_action_pressed(&"ui_focus_next") or event.is_action_pressed(&"ui_right"):
		_step(1)
	elif event.is_action_pressed(&"ui_focus_prev") or event.is_action_pressed(&"ui_left"):
		_step(-1)
	elif event.is_action_pressed(&"ui_accept") and _is_there(_hovered):
		get_viewport().set_input_as_handled()
		if held != null:
			_give(_hovered)
		else:
			_pick(_hovered)


func hold(thing: VillageThing) -> void:
	held = thing
	_home = thing.position
	_hover(null)
	thing.z_index = HELD_LAYER
	for target in thing.targets:
		if target.can_be_picked():
			target.show_hint(true)
	picked_up.emit(thing)


## Puts what is held back where it was
func let_go() -> void:
	_pressed = null
	if held == null:
		return
	var thing := held
	held = null
	if is_instance_valid(thing):
		_hide_targets(thing)
		thing.z_index = 0
		thing.position = _home
	put_down.emit()


## For when the picture has changed: what the mouse was on may not be there to pick any more
func look_again() -> void:
	if _is_there(_hovered) and _hovered not in stage.things():
		_hover(null)


func _move(at: Vector2) -> void:
	if held != null:
		if not _is_there(held):
			let_go()
			return
		held.global_position = at - _grip
		_hover(_target_at(at))
		return
	_hover(_thing_at(at))


func _press(at: Vector2) -> void:
	_pressed_at = at
	if held != null:
		_give(_target_at(at))
		return
	_pressed = _thing_at(at)
	if _pressed != null and _pressed.can_be_held:
		_grip = at - _pressed.global_position
		hold(_pressed)


func _release(at: Vector2) -> void:
	if held != null:
		# Let go of without moving, it was a click: it stays in hand until the next one
		if at.distance_to(_pressed_at) > DRAG_DISTANCE:
			_give(_target_at(at))
		return
	if _is_there(_pressed) and _pressed == _thing_at(at):
		_pick(_pressed)
	_pressed = null


func _pick(thing: VillageThing) -> void:
	if thing.can_be_held:
		_grip = thing.size / 2.0
		hold(thing)
		_step(1)
	else:
		thing.picked.emit()


func _give(target: VillageThing) -> void:
	var thing := held
	let_go()
	_hover(null)
	if target != null:
		target.given.emit(thing)


func _thing_at(at: Vector2) -> VillageThing:
	var all := stage.things()
	for i in range(all.size() - 1, -1, -1):
		if _can_start_with(all[i]) and all[i].is_under(at):
			return all[i]
	return null


func _target_at(at: Vector2) -> VillageThing:
	for target in held.targets:
		if target.is_under(at):
			return target
	return null


## Whether there is anything to do with it, or to read, with empty hands
func _can_start_with(thing: VillageThing) -> bool:
	return not thing.is_target_only and not thing.hint.is_empty()


## Goes to the next thing there is, for playing with the keys
func _step(by: int) -> void:
	get_viewport().set_input_as_handled()
	var all := held.targets if held != null else stage.things().filter(_can_start_with)
	all = all.filter(func(t: VillageThing) -> bool: return t.can_be_picked())
	if all.is_empty():
		return
	var index := all.find(_hovered)
	_hover(all[wrapi(index + by if index >= 0 else 0, 0, all.size())])


func _hover(thing: VillageThing) -> void:
	if _hovered == thing:
		return
	if _is_there(_hovered):
		_hovered.hover(false)
		if held != null and _hovered in held.targets:
			_hovered.show_hint(true)
	_hovered = thing
	if thing != null:
		thing.hover(true)
		SoundPlayer.play(Sounds.BUTTON_HOVER)


func _hide_targets(thing: VillageThing) -> void:
	for target in thing.targets:
		if is_instance_valid(target):
			target.hover(false)
			target.show_hint(false)


## Things can be gone by the time the mouse moves, as pictures are laid out again
func _is_there(thing: Variant) -> bool:
	return is_instance_valid(thing) and not thing.is_queued_for_deletion()
