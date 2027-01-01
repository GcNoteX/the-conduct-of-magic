class_name BindingPen
extends Node

## Decides what the mouse does on a BindingView: drag from node to node to draw threads, go back
## over the last one to undo it, click a plain thread to erase it, or click a finished
## enchantment to take it off.

## All in threads: how close the mouse has to be
const START_REACH := 0.3
const NODE_REACH := 0.36
const THREAD_REACH := 0.16
const ENCHANTMENT_REACH := 0.22
## How finely a fast mouse movement is followed
const STEP := 0.12
## No node is close enough
const NOWHERE := Vector2i(9999, 9999)

var enabled := true

var _view: BindingView
var _drawing := false
var _at := Vector2i.ZERO
var _last_point := Vector2.ZERO
## Every step taken: where `from`, and whether it `drew` a new thread
var _path: Array[Dictionary] = []


func _init(view: BindingView) -> void:
	_view = view
	view.gui_input.connect(_on_input)


func _on_input(event: InputEvent) -> void:
	if not enabled or _view.board == null:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_press(_view.to_threads(event.position))
		elif _drawing:
			_follow(_view.to_threads(event.position))
			_lift()
	elif event is InputEventMouseMotion and _drawing:
		_follow(_view.to_threads(event.position))


func _press(point: Vector2) -> void:
	var board := _view.board
	var start := _node_near(point, START_REACH)
	if start != NOWHERE:
		_drawing = true
		_at = start
		_last_point = point
		_path.clear()
		_view.show_wells = false
		return
	for p in board.placed:
		for t in p.threads():
			if _distance_to(point, t) < ENCHANTMENT_REACH:
				board.remove(p)
				board.announced.emit("%s came off." % p.shape.display_name)
				return
	for t: Vector4i in board.threads.keys():
		if _distance_to(point, t) < THREAD_REACH:
			board.erase_thread(t)
			return


func _follow(point: Vector2) -> void:
	var steps := maxi(1, ceili(point.distance_to(_last_point) / STEP))
	for i in range(1, steps + 1):
		var near := _node_near(_last_point.lerp(point, float(i) / steps), NODE_REACH)
		if near != NOWHERE and near != _at:
			_reach(near)
	_last_point = point
	_view.loose_from = Binding.to_point(_at)
	_view.loose_to = point
	_view.queue_redraw()


func _reach(next: Vector2i) -> void:
	if Hex.distance(_at, next) != 1:
		return
	if not _path.is_empty() and _path[-1].from == next:
		var undone: Dictionary = _path.pop_back()
		if undone.drew:
			_view.board.erase_thread(Binding.thread(_at, next))
		_at = next
		return
	_path.append({from = _at, drew = _view.board.draw_thread(_at, next)})
	_at = next


func _lift() -> void:
	_drawing = false
	_view.loose_from = Vector2.ZERO
	_view.loose_to = Vector2.ZERO
	if _path.is_empty():
		_view.queue_redraw()
	else:
		_view.board.settle(_at)


func _node_near(point: Vector2, reach: float) -> Vector2i:
	var best := NOWHERE
	for cell in _view.board.binding.nodes:
		var away := Binding.to_point(cell).distance_to(point)
		if away < reach:
			reach = away
			best = cell
	return best


func _distance_to(point: Vector2, t: Vector4i) -> float:
	var ends := Binding.thread_ends(t)
	return point.distance_to(
		Geometry2D.get_closest_point_to_segment(
			point, Binding.to_point(ends[0]), Binding.to_point(ends[1])
		)
	)
