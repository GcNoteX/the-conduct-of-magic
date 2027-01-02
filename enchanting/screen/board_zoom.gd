class_name BoardZoom
extends Node

## Moves a BindingView closer or further with the wheel, and drags it with the middle or right
## mouse button once it is closer

const CLOSEST := 3.0
const STEP := 1.2
const DRAG_BUTTONS := MOUSE_BUTTON_MASK_MIDDLE | MOUSE_BUTTON_MASK_RIGHT

var _view: BindingView


func _init(view: BindingView) -> void:
	_view = view
	view.gui_input.connect(_on_input)


## Closer by a number of steps, or further with a negative one, keeping the middle in place
func step(steps: float) -> void:
	_zoom_at(_view.size / 2.0, steps)


func fit() -> void:
	_zoom_at(_view.size / 2.0, -INF)


func _on_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_zoom_at(event.position, 1.0)
			_view.accept_event()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_zoom_at(event.position, -1.0)
			_view.accept_event()
	elif event is InputEventMouseMotion and event.button_mask & DRAG_BUTTONS:
		if _view.zoom > 1.0:
			_view.pan += event.relative
			_keep_in_reach()


## The point under `at` stays under it
func _zoom_at(at: Vector2, steps: float) -> void:
	if _view.board == null or _view.board.binding.nodes.is_empty():
		return
	var point := _view.to_threads(at)
	_view.zoom = clampf(_view.zoom * pow(STEP, steps), 1.0, CLOSEST)
	_view.place(_view.wanted_unit(), true)
	_view.pan += at - _view.from_threads(point)
	_keep_in_reach()


## Never so far that the board is lost
func _keep_in_reach() -> void:
	var most := _view.size / 2.0 * (_view.zoom - 1.0)
	_view.pan = _view.pan.clamp(-most, most)
	_view.place(_view.unit(), false)
