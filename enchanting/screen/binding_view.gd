class_name BindingView
extends Control

## Shows an EnchantingBoard: the nodes, drawn threads, and enchantments growing as they wake up.
## It only draws; the BindingPen decides what the mouse does.

const GROW_SECONDS := 0.7
## The fewest threads that fit from the middle to the edge, so small bindings don't fill the view
const SMALLEST_REACH := 2.4
const THREAD_COLOUR := Color("eef1ff")
const WRONG_COLOUR := Color("ff9aa8")
const WELL_COLOUR := Color("e8402a")

var board: EnchantingBoard
## Show every well instead of only the lit ones
var show_wells := false:
	set(value):
		show_wells = value
		queue_redraw()
## The thread being pulled from a node to the mouse; equal points draw nothing
var loose_from := Vector2.ZERO
var loose_to := Vector2.ZERO

var _growing: Dictionary[PlacedEnchantment, float] = {}


func show_board(new_board: EnchantingBoard) -> void:
	if board != null:
		board.changed.disconnect(queue_redraw)
		board.completed.disconnect(_on_completed)
	board = new_board
	_growing.clear()
	board.changed.connect(queue_redraw)
	board.completed.connect(_on_completed)
	queue_redraw()


func unit() -> float:
	var reach := SMALLEST_REACH
	if board != null:
		for cell in board.binding.nodes:
			var p := Binding.to_point(cell)
			reach = maxf(reach, maxf(absf(p.x), absf(p.y)) + 0.8)
	return minf(size.x, size.y) / 2.0 / reach


func to_threads(at: Vector2) -> Vector2:
	return (at - size / 2.0) / unit()


func _process(delta: float) -> void:
	if _growing.is_empty():
		return
	for p: PlacedEnchantment in _growing.keys():
		_growing[p] += delta / GROW_SECONDS
		if _growing[p] >= 1.0:
			_growing.erase(p)
	queue_redraw()


func _draw() -> void:
	draw_style_box(_backdrop(), Rect2(Vector2.ZERO, size))
	if board == null:
		return
	var painter := EnchantmentPainter.new(self, size / 2.0, unit())
	if board.binding.nodes.is_empty():
		var font := get_theme_default_font()
		var text := "Insert a reagent to start"
		var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		draw_string(
			font,
			size / 2.0 - Vector2(width / 2.0, 0),
			text,
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			30,
			Color(CandlelitStyles.CREAM, 0.7)
		)
		return
	_draw_wells(painter)
	_draw_threads(painter)
	var in_use: Dictionary[Vector2i, bool] = {}
	for p in board.placed:
		if not _growing.has(p):
			for cell in p.cells():
				in_use[cell] = true
	for cell in board.binding.nodes:
		if not in_use.has(cell):
			painter.node(cell, board.binding.nodes[cell])
	var taken := board.claimed()
	taken.merge(board.threads)
	for p in board.placed:
		painter.enchantment(p, _ease_out(_growing.get(p, 1.0)), taken, board.binding.nodes)
	for cell in board.wrong_nodes:
		draw_arc(
			painter.place(Binding.to_point(cell)),
			0.27 * painter.unit,
			0.0,
			TAU,
			48,
			WRONG_COLOUR,
			0.04 * painter.unit,
			true
		)


func _draw_wells(painter: EnchantmentPainter) -> void:
	for t in board.essence.traits:
		var wells := board.wells(t.element)
		for triangle in wells:
			if wells[triangle]:
				painter.well(triangle, Color(WELL_COLOUR, 0.95 if show_wells else 0.5))
			elif show_wells:
				painter.well(triangle, Color(WELL_COLOUR, 0.18))


func _draw_threads(painter: EnchantmentPainter) -> void:
	var claimed := board.claimed()
	for t in board.binding.all_threads():
		if claimed.has(t) or board.threads.has(t):
			continue
		var ends := Binding.thread_ends(t)
		var by := maxi(board.binding.added_by[ends[0]], board.binding.added_by[ends[1]])
		painter.dotted_thread(t, Color(board.reagents[by].colour, 0.6))
	var drawn: Array[Vector4i] = board.threads.keys()
	for p in _growing:
		if p in board.placed:
			drawn.append_array(p.threads())
	for t in drawn:
		painter.thread(t, 0.14, Color(THREAD_COLOUR, 0.14))
		painter.thread(t, 0.05, THREAD_COLOUR)
	if loose_from != loose_to:
		painter.stroke(
			PackedVector2Array([painter.place(loose_from), painter.place(loose_to)]),
			0.04,
			Color(THREAD_COLOUR, 0.6)
		)


func _on_completed(p: PlacedEnchantment) -> void:
	_growing[p] = 0.02


## Runs a little past the end and settles back
func _ease_out(at: float) -> float:
	var z := at - 1.0
	return maxf(0.02, 1.0 + 2.2 * z * z * z + 1.2 * z * z)


func _backdrop() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = CandlelitStyles.NIGHT
	box.set_corner_radius_all(18)
	box.border_color = Color("3b2857")
	box.set_border_width_all(2)
	return box
