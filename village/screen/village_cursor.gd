class_name VillageCursor
extends Node

## Decides what the mouse and the keys do in the shop and the village: what is under the mouse, and
## what is picked. Picking the ground is for walking. Tab and Enter do the same as the mouse.

## Moving less than this is still a click
const DRAG_FROM := 8.0

var is_enabled := true:
	set(value):
		is_enabled = value
		if not value:
			_pressed = null
			_hover(null)

var stage: VillageStage:
	set(value):
		_pressed = null
		_hover(null)
		stage = value

var _hovered: VillageThing
var _pressed: VillageThing
## Where the button went down on something that can be dragged, and whether it has moved since
var _pressed_at := Vector2.ZERO
var _is_dragging := false


func _unhandled_input(event: InputEvent) -> void:
	if not is_enabled or stage == null:
		return
	if event is InputEventMouseMotion:
		_move(event.position)
	elif event is InputEventMouseButton:
		_use_button(event)
	elif event.is_action_pressed(&"ui_focus_next") or event.is_action_pressed(&"ui_right"):
		_step(1)
	elif event.is_action_pressed(&"ui_focus_prev") or event.is_action_pressed(&"ui_left"):
		_step(-1)
	elif event.is_action_pressed(&"ui_accept") and _is_there(_hovered):
		get_viewport().set_input_as_handled()
		_hovered.picked.emit()


## For when the picture has changed: what the mouse was on may not be there to pick any more
func look_again() -> void:
	if _is_there(_hovered) and _hovered not in stage.things():
		_hover(null)


func _use_button(event: InputEventMouseButton) -> void:
	if event.button_index == MOUSE_BUTTON_LEFT:
		get_viewport().set_input_as_handled()
		if event.pressed:
			_press(event.position)
		else:
			_release(event.position)


func _move(at: Vector2) -> void:
	if not _is_there(_pressed) or not _pressed.can_be_dragged:
		_hover(_thing_at(at))
		return
	if not _is_dragging and at.distance_to(_pressed_at) > DRAG_FROM:
		_is_dragging = true
		stage.grab(_pressed, _on_stage(_pressed_at))
	if _is_dragging:
		stage.drag_to(_on_stage(at))


func _press(at: Vector2) -> void:
	_pressed = _thing_at(at)
	_pressed_at = at
	if _pressed == null:
		stage.pick_ground(_on_stage(at))


## People move, so somebody counts as picked even if they left the mouse behind meanwhile
func _release(at: Vector2) -> void:
	if _is_dragging:
		_is_dragging = false
		_pressed = null
		stage.drop(_on_stage(at))
		look_again()
		return
	if _is_there(_pressed) and (_pressed is VillageWalker or _pressed == _thing_at(at)):
		_pressed.picked.emit()
	_pressed = null


func _on_stage(at: Vector2) -> Vector2:
	return stage.get_global_transform_with_canvas().affine_inverse() * at


func _thing_at(at: Vector2) -> VillageThing:
	var all := stage.things()
	for i in range(all.size() - 1, -1, -1):
		if all[i].is_of_use() and all[i].is_under(at):
			return all[i]
	return null


## Goes to the next thing there is, for playing with the keys
func _step(by: int) -> void:
	get_viewport().set_input_as_handled()
	var all := stage.things().filter(func(t: VillageThing) -> bool: return t.is_of_use())
	if all.is_empty():
		return
	var index := all.find(_hovered)
	_hover(all[wrapi(index + by if index >= 0 else 0, 0, all.size())])


func _hover(thing: VillageThing) -> void:
	if _is_there(_hovered):
		if _hovered == thing:
			return
		_hovered.hover(false)
	elif thing == null:
		_hovered = null
		return
	_hovered = thing
	if thing != null:
		thing.hover(true)
		SoundPlayer.play(Sounds.BUTTON_HOVER)


## Things can be gone by the time the mouse moves, as pictures are laid out again
func _is_there(thing: Variant) -> bool:
	return is_instance_valid(thing) and not thing.is_queued_for_deletion()
