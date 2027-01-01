@tool
class_name GrowthView
extends Control

## Shows a binding as it grows, one reagent after another, with the game's own drawing. It can lay
## an enchantment on it, and point out what an essence's rules changed.

const SECONDS_EACH := 0.55
## The fewest threads that fit from the middle to the edge, so small bindings don't fill the view
const SMALLEST_REACH := Vector2(2.6, 2.2)
const CHANGED := Color("ffd27a")
const WELL := Color("e8402a")

## Show the triangles a trait counts
var show_wells := false:
	set(value):
		show_wells = value
		queue_redraw()

var _binding := Binding.new()
var _reagents: Array[ReagentDefinition] = []
var _essence: EssenceDefinition
## The nodes a rule of the essence changed
var _changed: Array[Vector2i] = []
var _placed: PlacedEnchantment
## Where an enchantment almost fits, instead of `_placed`
var _miss: NearMiss
## How many reagents have grown, counting up as it plays
var _shown := 0.0
var _reach := SMALLEST_REACH


## Shows what a row of reagents grows. With `play` it grows one reagent at a time.
func show_row(
	essence: EssenceDefinition, reagents: Array[ReagentDefinition], play: bool = false
) -> void:
	_essence = essence
	_reagents = reagents.filter(ContentProblems.can_grow)
	_placed = null
	_miss = null
	_changed.clear()
	_binding = Binding.new()
	if ContentProblems.can_apply(essence):
		_binding = Binding.grown(essence, _reagents)
		var bare := essence.duplicate() as EssenceDefinition
		bare.rules = []
		var before := Binding.grown(bare, _reagents)
		for cell in _binding.nodes:
			if before.nodes.get(cell) != _binding.nodes[cell]:
				_changed.append(cell)
	_reach = SMALLEST_REACH
	for cell in _binding.nodes:
		_reach = _reach.max(Binding.to_point(cell).abs() + Vector2(0.6, 0.6))
	_shown = 0.0 if play else float(_reagents.size())
	queue_redraw()


## Lays a finished enchantment on the binding
func lay(placed: PlacedEnchantment) -> void:
	_placed = placed
	_miss = null
	queue_redraw()


## Shows where an enchantment almost fits, with the wrong nodes crossed out. Null shows nothing.
func lay_almost(miss: NearMiss) -> void:
	_placed = null
	_miss = miss
	queue_redraw()


func grown() -> Binding:
	return _binding


func play() -> void:
	_shown = 0.0
	queue_redraw()


## How many nodes of each type there are, such as "19 nodes: 15 plain mana, 4 fire"
func describe() -> String:
	if _binding.nodes.is_empty():
		return "Nothing has grown yet."
	var counts: Dictionary[NodeType, int] = {}
	for cell in _binding.nodes:
		var type := _binding.nodes[cell]
		counts[type] = counts.get(type, 0) + 1
	var parts: PackedStringArray = []
	for type in counts:
		parts.append("%d %s" % [counts[type], type.display_name.to_lower()])
	return "%d nodes: %s" % [_binding.nodes.size(), PlainWords.list(parts)]


func changed_count() -> int:
	return _changed.size()


func _process(delta: float) -> void:
	if _shown < _reagents.size():
		_shown = minf(_reagents.size(), _shown + delta / SECONDS_EACH)
		queue_redraw()


func _draw() -> void:
	draw_style_box(WorkshopStyle.night_box(), Rect2(Vector2.ZERO, size))
	if _binding.nodes.is_empty():
		return
	var unit := minf(size.x / _reach.x, size.y / _reach.y) / 2.0
	var painter := EnchantmentPainter.new(self, size / 2.0, unit)
	if show_wells and _shown >= _reagents.size():
		for t in _essence.traits:
			_draw_wells(painter, t.element)
	var drawn: Array[Vector4i] = []
	if _placed != null:
		drawn = _placed.threads()
	for t in _binding.all_threads():
		if t in drawn:
			continue
		var ends := Binding.thread_ends(t)
		var by := maxi(_binding.added_by[ends[0]], _binding.added_by[ends[1]])
		var seen := clampf(_shown - by, 0.0, 1.0)
		if seen > 0.0:
			painter.dotted_thread(t, Color(_reagents[by].colour, 0.6 * seen))
	var covered: Array[Vector2i] = []
	if _placed != null:
		covered = _placed.cells()
	for cell in _binding.nodes:
		var seen := clampf(_shown - _binding.added_by[cell], 0.0, 1.0)
		if seen > 0.0 and cell not in covered:
			_draw_node(painter, cell, seen)
	if _placed != null and _shown >= _reagents.size():
		painter.enchantment(_placed)
	if _miss != null and _shown >= _reagents.size():
		_draw_miss(painter)


func _draw_miss(painter: EnchantmentPainter) -> void:
	for t in _miss.placed.threads():
		painter.thread(t, 0.07, Color(_miss.placed.shape.colour, 0.8))
	for cell in _miss.placed.cells():
		painter.node(cell, _binding.nodes[cell])
	for cell in _miss.wrong:
		painter.cross(cell, WorkshopStyle.BAD)


func _draw_node(painter: EnchantmentPainter, cell: Vector2i, seen: float) -> void:
	painter.node(cell, _binding.nodes[cell], seen)
	if seen < 1.0:
		var at := painter.place(Binding.to_point(cell))
		var colour := Color(_reagents[_binding.added_by[cell]].colour, 1.0 - seen)
		draw_arc(at, (0.2 + 0.25 * seen) * painter.unit, 0.0, TAU, 32, colour, 2.0, true)
	elif cell in _changed:
		var at := painter.place(Binding.to_point(cell))
		draw_arc(at, 0.27 * painter.unit, 0.0, TAU, 40, CHANGED, 0.03 * painter.unit, true)


func _draw_wells(painter: EnchantmentPainter, element: NodeType) -> void:
	for triangle in _binding.triangles():
		for cell in triangle:
			if _binding.nodes[Vector2i(cell)] == element:
				painter.well(triangle, Color(WELL, 0.3))
				break
