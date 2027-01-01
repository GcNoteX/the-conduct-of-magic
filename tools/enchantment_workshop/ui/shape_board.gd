@tool
class_name ShapeBoard
extends Control

## The board an enchantment is drawn on. It has the same triangles, nodes and threads as the
## player's, and the same pen: drag to draw, go back to undo, click a thread to take it away.

## A stroke, or a change of one node, is starting. Change the draft after this.
signal edit_started(label: String)
signal edit_moved
signal edit_finished

## How many cells the board reaches from its middle, at least and at most
const SMALLEST_REACH := 3
const LARGEST_REACH := 6
const NODE_REACH := 0.3
const DRAG_REACH := 0.36
const THREAD_REACH := 0.16
const STEP := 0.12
const NOWHERE := Vector2i(9999, 9999)
const NO_THREAD := Vector4i.ZERO
const GROW_SECONDS := 0.7
const DOTS := Color("8f83b5")

var shape: EnchantmentShape
## The type new nodes get, and the one a clicked node becomes. Null means any type will do.
var type: NodeType
## Draw the glowing result instead of bare threads
var show_finished := true:
	set(value):
		show_finished = value
		queue_redraw()

## Where the shape's (0, 0) cell sits on the board
var _shift := Vector2i.ZERO
var _reach := SMALLEST_REACH
var _drawing := false
var _moved := false
var _at := Vector2i.ZERO
var _last_point := Vector2.ZERO
var _mouse := Vector2.ZERO
## Every step of the stroke: where `from`, and whether it `drew` a thread
var _path: Array[Dictionary] = []
var _hover_cell := NOWHERE
var _hover_thread := NO_THREAD
var _grown := 1.0


func _init() -> void:
	focus_mode = Control.FOCUS_CLICK
	mouse_exited.connect(_hover.bind(Vector2(INF, INF)))


func open(new_shape: EnchantmentShape) -> void:
	if _drawing:
		_drawing = false
		edit_finished.emit()
	shape = new_shape
	centre()


## Shows the same enchantment after its draft was replaced, without moving the board
func follow(new_shape: EnchantmentShape) -> void:
	shape = new_shape
	for cell in shape.cells:
		if Hex.distance(Vector2i.ZERO, cell + _shift) > _reach:
			centre()
			break
	queue_redraw()


## Puts the shape in the middle, with room to draw on every side
func centre() -> void:
	_shift = Vector2i.ZERO
	_reach = SMALLEST_REACH
	if not shape.cells.is_empty():
		var best := INF
		for cell in shape.cells:
			for near: Vector2i in Hex.neighbours(cell) + [cell]:
				var far := 0.0
				for other in shape.cells:
					far = maxf(far, Binding.to_point(near).distance_to(Binding.to_point(other)))
				if far < best - 0.001:
					best = far
					_shift = -near
		for cell in shape.cells:
			var need := Hex.distance(Vector2i.ZERO, cell + _shift) + 1
			_reach = clampi(need, _reach, LARGEST_REACH)
	queue_redraw()


## Plays how it wakes up
func wake() -> void:
	_grown = 0.02
	queue_redraw()


func is_drawing() -> bool:
	return _drawing


func unit() -> float:
	var tall := (_reach * Hex.SQRT3 / 2.0 + 0.45) * 2.0
	return minf(size.x / (_reach * 2.0 + 1.0), size.y / tall)


## Where one of the shape's cells is, in this control
func place_of(cell: Vector2i) -> Vector2:
	return size / 2.0 + Binding.to_point(cell + _shift) * unit()


func _process(delta: float) -> void:
	if _grown < 1.0:
		_grown = minf(1.0, _grown + delta / GROW_SECONDS)
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if shape == null:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_press(_to_threads(event.position))
			accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT and not _drawing:
			_take_away(_to_threads(event.position))
			accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and _drawing:
		_follow_mouse(_to_threads(event.position))
		_lift()
		accept_event()
	elif event is InputEventMouseMotion:
		if _drawing and not event.button_mask & MOUSE_BUTTON_MASK_LEFT:
			_lift()
		elif _drawing:
			_follow_mouse(_to_threads(event.position))
		else:
			_hover(_to_threads(event.position))


func _press(point: Vector2) -> void:
	var start := _cell_near(point, NODE_REACH)
	if start != NOWHERE:
		_drawing = true
		_moved = false
		_at = start
		_last_point = point
		_mouse = point
		_path.clear()
		edit_started.emit("Draw")
		return
	var t := _thread_near(point)
	if t != NO_THREAD:
		_erase(t)


## Right click: takes away a node with all its threads, or one thread
func _take_away(point: Vector2) -> void:
	var cell := _cell_near(point, NODE_REACH)
	if cell != NOWHERE and cell in shape.cells:
		edit_started.emit("Take a node away")
		for next in Hex.neighbours(cell):
			ShapeEditing.remove_thread(shape, cell, next)
		_end_edit()
		return
	var t := _thread_near(point)
	if t != NO_THREAD:
		_erase(t)


func _erase(t: Vector4i) -> void:
	edit_started.emit("Take a thread away")
	var ends := Binding.thread_ends(t)
	ShapeEditing.remove_thread(shape, ends[0], ends[1])
	_end_edit()


func _follow_mouse(point: Vector2) -> void:
	var steps := maxi(1, ceili(point.distance_to(_last_point) / STEP))
	for i in range(1, steps + 1):
		var near := _cell_near(_last_point.lerp(point, float(i) / steps), DRAG_REACH)
		if near != NOWHERE and near != _at:
			_step_to(near)
	_last_point = point
	_mouse = point
	queue_redraw()


func _step_to(next: Vector2i) -> void:
	if Hex.distance(_at, next) != 1:
		return
	_moved = true
	if not _path.is_empty() and _path[-1].from == next:
		if _path.pop_back().drew:
			ShapeEditing.remove_thread(shape, _at, next)
	else:
		var is_new := not ShapeEditing.has_thread(shape, _at, next)
		ShapeEditing.add_thread(shape, _at, next, type)
		_path.append({from = _at, drew = is_new})
	_at = next
	edit_moved.emit()


func _lift() -> void:
	_drawing = false
	if not _moved and _at in shape.cells:
		ShapeEditing.set_type(shape, _at, type)
	_end_edit()


func _end_edit() -> void:
	edit_finished.emit()
	_hover(_mouse)
	queue_redraw()


func _hover(point: Vector2) -> void:
	_mouse = point
	var cell := _cell_near(point, NODE_REACH)
	var t := _thread_near(point) if cell == NOWHERE else NO_THREAD
	if cell != _hover_cell or t != _hover_thread:
		_hover_cell = cell
		_hover_thread = t
		queue_redraw()


func _to_threads(at: Vector2) -> Vector2:
	return (at - size / 2.0) / unit() - Binding.to_point(_shift)


func _cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for q in range(-_reach, _reach + 1):
		for r in range(-_reach, _reach + 1):
			if Hex.distance(Vector2i.ZERO, Vector2i(q, r)) <= _reach:
				out.append(Vector2i(q, r) - _shift)
	return out


func _cell_near(point: Vector2, reach: float) -> Vector2i:
	var best := NOWHERE
	if not point.is_finite():
		return best
	for cell in _cells():
		var away := Binding.to_point(cell).distance_to(point)
		if away < reach:
			reach = away
			best = cell
	return best


func _thread_near(point: Vector2) -> Vector4i:
	if shape == null or not point.is_finite():
		return NO_THREAD
	for link in shape.links:
		var a := Binding.to_point(shape.cells[link.x])
		var b := Binding.to_point(shape.cells[link.y])
		if Geometry2D.get_closest_point_to_segment(point, a, b).distance_to(point) < THREAD_REACH:
			return Binding.thread(shape.cells[link.x], shape.cells[link.y])
	return NO_THREAD


func _draw() -> void:
	draw_style_box(WorkshopStyle.night_box(), Rect2(Vector2.ZERO, size))
	if shape == null:
		return
	var middle := size / 2.0 + Binding.to_point(_shift) * unit()
	var painter := EnchantmentPainter.new(self, middle, unit())
	_draw_empty(painter)
	var is_dressed := shape.link_art != null and shape.end_art != null
	if show_finished and not _drawing and is_dressed and not shape.cells.is_empty():
		painter.enchantment(PlacedEnchantment.create(shape, 0, Vector2i.ZERO), _grown)
	else:
		_draw_bare(painter)
	_draw_hover(painter)


## The spots and lines nothing is drawn on yet
func _draw_empty(painter: EnchantmentPainter) -> void:
	for cell in _cells():
		for next: Vector2i in [
			cell + Vector2i(1, 0), cell + Vector2i(0, 1), cell + Vector2i(-1, 1)
		]:
			if Hex.distance(-_shift, next) > _reach or ShapeEditing.has_thread(shape, cell, next):
				continue
			painter.dotted_thread(Binding.thread(cell, next), Color(DOTS, 0.3))
		if cell not in shape.cells:
			var at := painter.place(Binding.to_point(cell))
			draw_circle(at, 0.1 * unit(), CandlelitStyles.NIGHT, true, -1.0, true)
			draw_circle(at, 0.05 * unit(), Color(DOTS, 0.75), true, -1.0, true)


func _draw_bare(painter: EnchantmentPainter) -> void:
	for link in shape.links:
		var t := Binding.thread(shape.cells[link.x], shape.cells[link.y])
		painter.thread(t, 0.14, Color(BindingView.THREAD_COLOUR, 0.14))
		painter.thread(t, 0.05, BindingView.THREAD_COLOUR)
	if _drawing:
		painter.stroke(
			PackedVector2Array([painter.place(Binding.to_point(_at)), painter.place(_mouse)]),
			0.04,
			Color(BindingView.THREAD_COLOUR, 0.6)
		)
	for i in shape.cells.size():
		if shape.types[i] != null:
			painter.node(shape.cells[i], shape.types[i])
		else:
			painter.any_node(shape.cells[i])


func _draw_hover(painter: EnchantmentPainter) -> void:
	if _drawing:
		return
	if _hover_cell != NOWHERE:
		var at := painter.place(Binding.to_point(_hover_cell))
		var colour := Color(CandlelitStyles.BRIGHT_GOLD, 0.9)
		draw_arc(at, 0.27 * unit(), 0.0, TAU, 48, colour, 0.02 * unit(), true)
	elif _hover_thread != NO_THREAD:
		painter.thread(_hover_thread, 0.16, Color(WorkshopStyle.BAD, 0.45))
