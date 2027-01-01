class_name BindingView
extends Control

## Shows an EnchantingBoard: the nodes, drawn threads, and enchantments growing as they wake up.
## It only draws; the BindingPen decides what the mouse does and the BoardZoom how close it is.
##
## Finished enchantments are costly to draw, so each has a layer of its own that is only drawn
## again when it changes. What follows the mouse is on a layer above them.

const GROW_SECONDS := 0.7
const SETTLE_SECONDS := 0.28
const FLASH_SECONDS := 0.3
## The fewest threads that fit from the middle to the edge, so small bindings don't fill the view
const SMALLEST_REACH := 2.4
## Room around the outermost nodes, in threads
const EDGE := 0.8
const THREAD_COLOUR := Color("eef1ff")
const WRONG_COLOUR := Color("ff9aa8")
const WELL_COLOUR := Color("e8402a")
const PROMPT := "Insert a reagent to start"
const PROMPT_SIZE := 30
const NAME_SIZE := 0.13
const CORNER := 18

var board: EnchantingBoard
## Show every well instead of only the lit ones
var show_wells := false:
	set(value):
		show_wells = value
		refresh()
## The thread being pulled from a node to the mouse; equal points draw nothing
var loose_from := Vector2.ZERO
var loose_to := Vector2.ZERO
## Where an enchantment would go, drawn faintly, and the nodes that stop it
var hint: PlacedEnchantment
var hint_wrong: Array[Vector2i] = []
## What is under the mouse, for the BindingPen to set
var hover := BoardSpot.new():
	set(value):
		if not value.same_as(hover):
			hover = value
			_top.queue_redraw()
## Nodes the pen could go to next
var next_nodes: Array[Vector2i] = []
## Room kept free on each side for things lying over the board: left, top, right, bottom
var margins := Vector4.ZERO:
	set(value):
		margins = value
		_fit_now()
var rounded := true:
	set(value):
		rounded = value
		queue_redraw()
## How much closer than "everything fits", and how far the middle is moved, in pixels
var zoom := 1.0
var pan := Vector2.ZERO

var _world := Control.new()
var _ground := Control.new()
var _done := Control.new()
var _hint_layer := Control.new()
var _top := Control.new()
var _sparks := SpellSparks.new()
var _layers: Dictionary[PlacedEnchantment, EnchantmentLayer] = {}
var _growing: Dictionary[PlacedEnchantment, float] = {}
## Nodes lighting up for a moment, by how far along they are from 0 to 1
var _flashes: Dictionary[Vector2i, float] = {}
var _arriving: Dictionary[Vector2i, float] = {}
var _known_nodes: Dictionary[Vector2i, NodeType] = {}
## Pixels per thread now, and when the layers were last drawn
var _unit := 100.0
var _drawn_unit := 100.0


func _init() -> void:
	clip_contents = true
	for layer: Control in [_world, _ground, _done, _hint_layer, _top]:
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_world)
	for layer: Node in [_ground, _done, _hint_layer, _top, _sparks]:
		_world.add_child(layer)
	_ground.draw.connect(_draw_ground)
	_hint_layer.draw.connect(_draw_hint)
	_top.draw.connect(_draw_top)
	resized.connect(_fit_now)
	mouse_exited.connect(func() -> void: hover = BoardSpot.new())


func _ready() -> void:
	Settings.changed.connect(refresh)


func show_board(new_board: EnchantingBoard) -> void:
	if board != null:
		board.changed.disconnect(_on_changed)
		board.completed.disconnect(_on_completed)
	board = new_board
	_growing.clear()
	_flashes.clear()
	_arriving.clear()
	_known_nodes = board.binding.nodes
	_sparks.stop()
	show_hint(null, [])
	zoom = 1.0
	pan = Vector2.ZERO
	loose_from = loose_to
	board.changed.connect(_on_changed)
	board.completed.connect(_on_completed)
	_fit_now()


func unit() -> float:
	return _unit


func to_threads(at: Vector2) -> Vector2:
	return (at - _middle()) / _unit


func from_threads(point: Vector2) -> Vector2:
	return _middle() + point * _unit


## Draws everything that depends on the board again
func refresh() -> void:
	queue_redraw()
	_ground.queue_redraw()
	_hint_layer.queue_redraw()
	_top.queue_redraw()
	_refresh_enchantments()


## Draws only what follows the mouse again
func refresh_pen() -> void:
	_top.queue_redraw()


func show_hint(new_hint: PlacedEnchantment, wrong: Array[Vector2i]) -> void:
	if hint == new_hint and hint_wrong == wrong:
		return
	hint = new_hint
	hint_wrong = wrong
	_hint_layer.queue_redraw()


## Lights a node up for a moment, such as when a thread catches on it
func flash(cell: Vector2i) -> void:
	if not EnchantingOptions.less_motion():
		_flashes[cell] = 0.0
		set_process(true)


## Moves and scales what is there. It is drawn sharp again once the size settles.
func place(new_unit: float, redraw: bool) -> void:
	_unit = new_unit
	if redraw:
		_drawn_unit = new_unit
		_sparks.scale = Vector2.ONE * (_drawn_unit / SpellSparks.UNIT)
		refresh()
	_world.position = _middle()
	_world.scale = Vector2.ONE * (_unit / _drawn_unit)


## Pixels per thread that shows the whole board, times the zoom
func wanted_unit() -> float:
	var reach := Vector2.ONE * SMALLEST_REACH
	if board != null:
		for cell in board.binding.nodes:
			var p := Binding.to_point(cell).abs() + Vector2.ONE * EDGE
			reach = reach.max(p)
	var room := (size - Vector2(margins.x + margins.z, margins.y + margins.w)) / 2.0 / reach
	return maxf(minf(room.x, room.y) * zoom, 1.0)


func _process(delta: float) -> void:
	for p: PlacedEnchantment in _growing.keys():
		_growing[p] += delta / GROW_SECONDS
		if _growing[p] >= 1.0:
			_growing.erase(p)
	for cell: Vector2i in _flashes.keys():
		_flashes[cell] += delta / FLASH_SECONDS
		if _flashes[cell] >= 1.0:
			_flashes.erase(cell)
	if not _arriving.is_empty():
		for cell: Vector2i in _arriving.keys():
			_arriving[cell] += delta / SETTLE_SECONDS
			if _arriving[cell] >= 1.0:
				_arriving.erase(cell)
		_ground.queue_redraw()
	var wanted := wanted_unit()
	if not is_equal_approx(_unit, wanted):
		var next := lerpf(_unit, wanted, 1.0 - exp(-delta * 16.0))
		if absf(next - wanted) < 0.3:
			next = wanted
		place(next, next == wanted)
	elif _growing.is_empty() and _flashes.is_empty() and _arriving.is_empty():
		set_process(false)
	_refresh_enchantments()
	_top.queue_redraw()


## Over a triangle that is lit, or that could be while they all show: what it is for
func _get_tooltip(at_position: Vector2) -> String:
	if board == null:
		return ""
	var point := to_threads(at_position)
	for rule in board.essence.traits:
		var wells := board.wells(rule.element)
		for triangle in wells:
			if not show_wells and not wells[triangle]:
				continue
			var corners: PackedVector2Array = []
			for cell in triangle:
				corners.append(Binding.to_point(Vector2i(cell)))
			if Geometry2D.is_point_in_polygon(point, corners):
				return TraitWords.explain(rule)
	return ""


func _draw() -> void:
	draw_style_box(_backdrop(), Rect2(Vector2.ZERO, size))
	if board == null or not board.binding.nodes.is_empty():
		return
	var font := get_theme_default_font()
	var font_size := roundi(PROMPT_SIZE * Settings.get_text_scale())
	var width := font.get_string_size(PROMPT, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(
		font,
		_middle() - Vector2(width / 2.0, 0),
		PROMPT,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		font_size,
		Color(CandlelitStyles.CREAM, 0.85)
	)


func _draw_ground() -> void:
	if board == null or board.binding.nodes.is_empty():
		return
	var painter := EnchantmentPainter.new(_ground, Vector2.ZERO, _drawn_unit)
	_draw_wells(painter)
	_draw_threads(painter)
	var names := EnchantingOptions.names_nodes()
	for cell in board.binding.nodes:
		var arriving := _ease_out(_arriving.get(cell, 1.0))
		painter.node(cell, board.binding.nodes[cell], minf(arriving, 1.0), arriving)
		if names:
			_draw_name(painter, cell)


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
		painter.dotted_thread(t, Color(board.reagents[by].colour.lightened(0.25), 0.75))
	var drawn: Array[Vector4i] = board.threads.keys()
	for p in _growing:
		if p in board.placed:
			drawn.append_array(p.threads())
	for t in drawn:
		painter.thread(t, 0.16, Color(THREAD_COLOUR, 0.16))
		painter.thread(t, 0.06, THREAD_COLOUR)


## The chosen enchantment's missing threads in dashes, and a ring round each node it uses
func _draw_hint() -> void:
	if hint == null:
		return
	var painter := EnchantmentPainter.new(_hint_layer, Vector2.ZERO, _drawn_unit)
	var colour := hint.shape.colour.lightened(0.2)
	var claimed := board.claimed()
	for t in hint.threads():
		if board.threads.has(t) or claimed.has(t):
			painter.thread(t, 0.11, Color(colour, 0.45))
		else:
			painter.dashed_thread(t, 0.045, Color(colour, 0.85))
	for cell in hint.cells():
		if cell not in hint_wrong:
			painter.ring(cell, 0.25, 0.022, Color(colour, 0.7))
		else:
			painter.cross(cell, WRONG_COLOUR)


func _draw_name(painter: EnchantmentPainter, cell: Vector2i) -> void:
	var font := get_theme_default_font()
	var text := board.binding.nodes[cell].display_name
	var font_size := maxi(roundi(NAME_SIZE * _drawn_unit * Settings.get_text_scale()), 12)
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var at := painter.place(Binding.to_point(cell) + Vector2(0.0, 0.43))
	at.x -= width / 2.0
	var colour := Color(CandlelitStyles.CREAM, 0.9)
	_ground.draw_string_outline(
		font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 6, CandlelitStyles.NIGHT
	)
	_ground.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, colour)


func _draw_top() -> void:
	if board == null:
		return
	var painter := EnchantmentPainter.new(_top, Vector2.ZERO, _drawn_unit)
	for cell in next_nodes:
		painter.ring(cell, 0.24, 0.02, Color(THREAD_COLOUR, 0.35))
	match hover.kind:
		BoardSpot.Kind.NODE:
			painter.ring(hover.cell, 0.26, 0.035, Color(CandlelitStyles.BRIGHT_GOLD, 0.95))
		BoardSpot.Kind.THREAD:
			painter.thread(hover.thread, 0.09, Color(WRONG_COLOUR, 0.55))
		BoardSpot.Kind.ENCHANTMENT:
			for cell in hover.enchantment.cells():
				painter.ring(cell, 0.3, 0.022, Color(WRONG_COLOUR, 0.8))
	if loose_from != loose_to:
		painter.stroke(
			PackedVector2Array([painter.place(loose_from), painter.place(loose_to)]),
			0.05,
			Color(THREAD_COLOUR, 0.75)
		)
	for cell in _flashes:
		var at := _flashes[cell]
		painter.ring(cell, 0.2 + 0.22 * at, 0.05 * (1.0 - at), Color(THREAD_COLOUR, 1.0 - at))
	for cell in board.wrong_nodes:
		painter.cross(cell, WRONG_COLOUR)


## Gives each finished enchantment its layer, and draws again only those that changed
func _refresh_enchantments() -> void:
	if board == null:
		return
	for p: PlacedEnchantment in _layers.keys():
		if p not in board.placed:
			_layers[p].queue_free()
			_layers.erase(p)
	var taken := board.claimed()
	taken.merge(board.threads)
	for p in board.placed:
		if not _layers.has(p):
			_layers[p] = EnchantmentLayer.new(p)
			_done.add_child(_layers[p])
		_layers[p].show_as(_drawn_unit, _ease_out(_growing.get(p, 1.0)), taken)


func _on_changed() -> void:
	if board.binding.nodes != _known_nodes:
		if not EnchantingOptions.less_motion():
			for cell in board.binding.nodes:
				if not _known_nodes.has(cell):
					_arriving[cell] = 0.0
		_known_nodes = board.binding.nodes
		zoom = 1.0
		pan = Vector2.ZERO
		if EnchantingOptions.less_motion():
			_fit_now()
		else:
			_world.position = _middle()
			set_process(true)
	refresh()


func _on_completed(p: PlacedEnchantment) -> void:
	if EnchantingOptions.less_motion():
		return
	_growing[p] = 0.02
	set_process(true)
	_sparks.burst(p)


func _fit_now() -> void:
	place(wanted_unit(), true)


func _middle() -> Vector2:
	var moved := Vector2(margins.x - margins.z, margins.y - margins.w) / 2.0
	return size / 2.0 + moved + pan


## Runs a little past the end and settles back
func _ease_out(at: float) -> float:
	var z := at - 1.0
	return maxf(0.02, 1.0 + 2.2 * z * z * z + 1.2 * z * z)


func _backdrop() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = CandlelitStyles.NIGHT
	if rounded:
		box.set_corner_radius_all(CORNER)
		box.border_color = Color("3b2857")
		box.set_border_width_all(2)
	return box
