class_name BindingPen
extends Node

## Decides what the mouse does on a BindingView. Drag from node to node to draw threads, and back
## over the last one to undo it. Or click one node after another. Clicking a plain thread erases
## it, and clicking a finished enchantment takes it off.

## The pen went down, so what follows is one stroke
signal started
## The pen came up. Whatever was completely drawn has woken up.
signal lifted
## Something the player should be told
signal said(text: String)

## All in threads: how close the mouse has to be
const START_REACH := 0.36
const NODE_REACH := 0.36
const THREAD_REACH := 0.16
const ENCHANTMENT_REACH := 0.22
## The mouse stays on a node a little longer than it takes to reach it, so nothing flickers
const KEEP_REACH := 0.44
## A press that moves further than this isn't a click
const CLICK_REACH := 0.2
## How finely a fast mouse movement is followed
const STEP := 0.12
## The most nodes in a row that a fast stroke can pass by and still have threads drawn to them
const MOST_MISSED := 2
## How far from the mouse's path a node may be and still count as passed
const MISSED_REACH := 0.75
## No node is close enough
const NOWHERE := Vector2i(9999, 9999)

var enabled := true:
	set(value):
		enabled = value
		if not enabled:
			stop()

var _view: BindingView
## The button is down and threads follow the mouse
var _drawing := false
## The pen waits on a node for the next click
var _waiting := false
var _at := Vector2i.ZERO
var _last_point := Vector2.ZERO
## Every step taken: where `from`, and whether it `drew` a new thread
var _path: Array[Dictionary] = []
## Where the mouse has been since it left `_at`
var _trail: PackedVector2Array = []
var _pressed_at := Vector2.ZERO
## The mouse has gone far enough since the press that it isn't a click any more
var _has_moved := false
## What a click that hasn't been let go of yet would take away
var _takes_away: BoardSpot
## Letting go puts the pen down, because the click was on the node it waited at
var _ends_here := false


func _init(view: BindingView) -> void:
	_view = view
	view.gui_input.connect(_on_input)


func is_drawing() -> bool:
	return _drawing


func is_waiting() -> bool:
	return _waiting


## Forgets what the mouse was doing. Threads already drawn stay.
func stop() -> void:
	var was_drawing := _drawing
	_drawing = false
	_waiting = false
	_takes_away = null
	_ends_here = false
	var has_drawn := was_drawing and not _path.is_empty()
	_path.clear()
	_clear_loose()
	if has_drawn and _view.board.binding.nodes.has(_at):
		# What is completely drawn by now has to wake up all the same
		_view.board.settle(_at, false)
	if was_drawing:
		lifted.emit()


## What a click at a point, in threads, would be about
func spot_at(point: Vector2) -> BoardSpot:
	var reach := START_REACH
	if _view.hover.kind == BoardSpot.Kind.NODE:
		if Binding.to_point(_view.hover.cell).distance_to(point) < KEEP_REACH:
			reach = KEEP_REACH
	var node := _node_near(point, reach)
	if node != NOWHERE:
		return BoardSpot.of_node(node)
	for p in _view.board.placed:
		for t in p.threads():
			if _distance_to(point, t) < ENCHANTMENT_REACH:
				return BoardSpot.of_enchantment(p)
	for t: Vector4i in _view.board.threads:
		if _distance_to(point, t) < THREAD_REACH:
			return BoardSpot.of_thread(t)
	return BoardSpot.new()


func _on_input(event: InputEvent) -> void:
	if not enabled or _view.board == null:
		return
	if event is InputEventMouseButton:
		var point := _view.to_threads(event.position)
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_press(point)
			else:
				_release(point)
		elif event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and _waiting:
			stop()
			_view.accept_event()
	elif event is InputEventMouseMotion:
		_move(_view.to_threads(event.position), event.button_mask & MOUSE_BUTTON_MASK_LEFT != 0)


func _press(point: Vector2) -> void:
	var spot := spot_at(point)
	_pressed_at = point
	_has_moved = false
	_last_point = point
	_ends_here = false
	_takes_away = null
	if spot.kind == BoardSpot.Kind.NODE:
		if _waiting and spot.cell == _at:
			_ends_here = true
			return
		_view.show_wells = false
		var from := _at
		if _waiting and _leads_to(from, spot.cell):
			_begin(from)
			for cell in Hex.line(from, spot.cell).slice(1):
				_step(cell)
		else:
			_begin(spot.cell)
	elif _waiting:
		# A near miss shouldn't take anything away
		stop()
	else:
		_takes_away = spot


func _move(point: Vector2, is_down: bool) -> void:
	if point.distance_to(_pressed_at) > CLICK_REACH:
		_has_moved = true
	if _drawing and not is_down:
		# It was let go somewhere this couldn't see
		_lift(false)
	elif _drawing:
		_follow(point)
	elif is_down and _ends_here:
		if _has_moved:
			# It wasn't a click but a stroke from the node where the pen waited
			_ends_here = false
			_view.show_wells = false
			_begin(_at)
			_follow(point)
	elif is_down and _takes_away != null:
		# The stroke started beside a node instead of on one
		if _has_moved:
			var node := _node_near(point, NODE_REACH)
			if node != NOWHERE:
				_takes_away = null
				_last_point = point
				_view.show_wells = false
				_begin(node)
				_follow(point)
	if not _drawing:
		_view.hover = spot_at(point)
		if _waiting:
			if not _view.board.binding.nodes.has(_at):
				stop()
			else:
				_view.next_nodes = _next_nodes()
				_pull_to(point)


func _release(point: Vector2) -> void:
	if _drawing:
		_follow(point)
		_lift(not _has_moved)
	elif _ends_here:
		stop()
		_view.board.settle(_at)
	elif _takes_away != null and not _has_moved:
		_take_away(_takes_away)
	_ends_here = false
	_takes_away = null
	_view.hover = spot_at(point)


func _take_away(spot: BoardSpot) -> void:
	match spot.kind:
		BoardSpot.Kind.ENCHANTMENT:
			_view.board.remove(spot.enchantment)
			said.emit("%s came off." % spot.enchantment.shape.display_name)
		BoardSpot.Kind.THREAD:
			_view.board.erase_thread(spot.thread)


func _begin(node: Vector2i) -> void:
	_drawing = true
	_waiting = false
	_at = node
	_path.clear()
	_trail.clear()
	_view.hover = BoardSpot.new()
	_view.next_nodes = _next_nodes()
	_view.flash(node)
	started.emit()


func _follow(point: Vector2) -> void:
	if not _view.board.binding.nodes.has(_at):
		stop()
		return
	var steps := maxi(1, ceili(point.distance_to(_last_point) / STEP))
	for i in range(1, steps + 1):
		var passed := _last_point.lerp(point, float(i) / steps)
		_trail.append(passed)
		var near := _node_near(passed, NODE_REACH)
		if near != NOWHERE and near != _at:
			_reach(near)
	_last_point = point
	_pull_to(point)


## Draws to a node the mouse has reached, by way of any it only just missed
func _reach(next: Vector2i) -> void:
	if Hex.distance(_at, next) == 1:
		if not _path.is_empty() and _path[-1].from == next:
			_go_back()
		else:
			_step(next)
		return
	# Going back over several threads at once, or over a gap
	for back in range(1, mini(MOST_MISSED + 1, _path.size()) + 1):
		if _path[-back].from == next:
			for i in back:
				_go_back()
			return
	for cell in _way_to(next):
		_step(cell)
	if _at != next:
		# There is no way there, so the pen carries on from the new node
		_path.append({from = _at, drew = false})
		_arrive(next)


func _step(next: Vector2i) -> void:
	_path.append({from = _at, drew = _view.board.draw_thread(_at, next)})
	_arrive(next)
	_view.flash(next)


func _go_back() -> void:
	var undone: Dictionary = _path.pop_back()
	if undone.drew:
		_view.board.erase_thread(Binding.thread(_at, undone.from))
	_arrive(undone.from)


func _arrive(next: Vector2i) -> void:
	_at = next
	_trail.clear()
	_view.next_nodes = _next_nodes()


## The pen comes up. A click leaves it waiting on the node for the next one.
func _lift(was_click: bool) -> void:
	_drawing = false
	_waiting = was_click
	_trail.clear()
	_clear_loose()
	if was_click:
		_view.next_nodes = _next_nodes()
	if not _path.is_empty():
		_view.board.settle(_at, not was_click)
	lifted.emit()


func _pull_to(point: Vector2) -> void:
	_view.loose_from = Binding.to_point(_at)
	_view.loose_to = point
	_view.refresh_pen()


func _clear_loose() -> void:
	_view.loose_from = Vector2.ZERO
	_view.loose_to = Vector2.ZERO
	_view.next_nodes = []
	_view.refresh_pen()


func _next_nodes() -> Array[Vector2i]:
	var nodes := _view.board.binding.nodes
	return Hex.neighbours(_at).filter(func(cell: Vector2i) -> bool: return nodes.has(cell))


## Whether one click can draw all the way: both nodes are in a straight row with no gaps
func _leads_to(from: Vector2i, to: Vector2i) -> bool:
	var away := to - from
	if away.x != 0 and away.y != 0 and away.x + away.y != 0:
		return false
	var nodes := _view.board.binding.nodes
	return Hex.line(from, to).all(func(cell: Vector2i) -> bool: return nodes.has(cell))


## The nodes from the pen to one further off, going by those nearest to where the mouse went.
## Empty if it is too far, or the mouse wasn't near enough to any.
func _way_to(next: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if Hex.distance(_at, next) > MOST_MISSED + 1:
		return out
	var here := _at
	while Hex.distance(here, next) > 1:
		var best := NOWHERE
		var nearest := MISSED_REACH
		for cell in Hex.neighbours(here):
			if Hex.distance(cell, next) >= Hex.distance(here, next):
				continue
			if _view.board.binding.nodes.has(cell) and _from_trail(cell) < nearest:
				nearest = _from_trail(cell)
				best = cell
		if best == NOWHERE:
			return []
		out.append(best)
		here = best
	out.append(next)
	return out


func _from_trail(cell: Vector2i) -> float:
	var out := INF
	for point in _trail:
		out = minf(out, point.distance_to(Binding.to_point(cell)))
	return out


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
