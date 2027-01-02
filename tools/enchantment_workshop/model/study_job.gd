@tool
class_name StudyJob
extends RefCounted

## Works out a ContentStudy a little at a time, so the screen never stops. It grows every row of
## reagents with the game's own rules and tries every enchantment on it. What it worked out before
## is kept, so a small change only costs a small search.

const SLICE_USEC := 8000
## Bindings kept before starting over, to not fill the memory in a long sitting
const MOST_KEPT := 4000

## The binding each row grows, by what the essence and the reagents say
static var _bindings: Dictionary[String, Binding] = {}
## The threads of every place a shape fits, by binding and by what the shape says
static var _places: Dictionary[String, Array] = {}
## The closest place of a shape that doesn't fit, by the same. Null if its outline doesn't either.
static var _misses: Dictionary[String, NearMiss] = {}

var study := ContentStudy.new()

var _prices: Dictionary[StringName, int] = {}
var _focus: EnchantmentShape
var _wishes: Array[TownWish] = []
var _signatures: Dictionary[Resource, String] = {}
var _rows: Array[StudiedOrder] = []
var _can_make_focus := false
var _next_row := 0
var _next_shape := 0
var _next_wish := 0
var _next_try := 0


## `prices` is what each reagent costs, by id. `focus` is the enchantment to try beside all the
## others, or null.
func _init(
	shapes: Array[EnchantmentShape],
	essences: Array[EssenceDefinition],
	reagents: Array[ReagentDefinition],
	prices: Dictionary[StringName, int] = {},
	focus: EnchantmentShape = null,
	wishes: Array[TownWish] = []
) -> void:
	_prices = prices
	_focus = focus
	study.focus = focus
	_wishes = wishes
	study.shapes = shapes.filter(func(s: EnchantmentShape) -> bool: return not s.links.is_empty())
	study.essences = essences
	# A reagent that can't grow yet would stop the search
	study.reagents = reagents.filter(ContentProblems.can_grow)
	for shape in study.shapes:
		_signatures[shape] = WorkshopItem.shape_signature(shape).md5_text()
	for essence in essences:
		_signatures[essence] = WorkshopItem.essence_signature(essence).md5_text()
	for reagent in study.reagents:
		_signatures[reagent] = ContentSignature.of(reagent.growth).md5_text()
	for essence in essences:
		if not ContentProblems.can_apply(essence):
			continue
		for row in DesignSolver.rows(essence, study.reagents):
			var order := StudiedOrder.new()
			order.essence = essence
			order.reagents.assign(row)
			order.cost = _cost(order.reagents)
			_rows.append(order)
	if _bindings.size() > MOST_KEPT:
		_bindings.clear()
		_places.clear()
		_misses.clear()


func is_done() -> bool:
	return _next_row >= _rows.size() and _next_wish >= _wishes.size()


## From 0 to 1
func progress() -> float:
	var all := _rows.size() + _wishes.size()
	return 1.0 if all == 0 else float(_next_row + _next_wish) / all


## Works for about this long. Returns whether it is done.
func run_for(usec: int = SLICE_USEC) -> bool:
	var until := Time.get_ticks_usec() + usec
	while not is_done() and Time.get_ticks_usec() < until:
		_step()
	return is_done()


## Does everything now
func run_all() -> ContentStudy:
	while not is_done():
		_step()
	return study


func _step() -> void:
	if _next_row >= _rows.size():
		_try_wish()
		return
	var order := _rows[_next_row]
	if _next_shape < study.shapes.size():
		var shape := study.shapes[_next_shape]
		var found := _places_of(shape, order)
		if not found.is_empty():
			order.ways[shape] = found.size()
		_next_shape += 1
		return
	_finish_row(order)
	study.orders.append(order)
	_next_row += 1
	_next_shape = 0


func _finish_row(order: StudiedOrder) -> void:
	var binding := _binding_of(order)
	order.nodes = binding.nodes.size()
	for t in order.essence.traits:
		if _most_wells(binding, t.element) >= t.wells_needed:
			order.traits.append(t)
	if _focus == null or _focus not in study.shapes:
		return
	if not order.allows(_focus):
		_look_closer(order)
		return
	_can_make_focus = true
	study.closest = null
	for other in study.shapes:
		if order.allows(other) and other != _focus:
			if _fit_together(_places_of(_focus, order), _places_of(other, order)):
				order.beside[other] = true


## Keeps the order that comes closest to the enchantment the study is about
func _look_closer(order: StudiedOrder) -> void:
	if _can_make_focus:
		return
	var key := "%s|%s" % [_key_of(order), _signatures[_focus]]
	if not _misses.has(key):
		_misses[key] = NearMiss.on(_binding_of(order), _focus)
	var miss := _misses[key]
	if miss == null:
		return
	var best := study.closest
	var is_better := best == null or miss.wrong.size() < best.wrong.size()
	if not is_better and miss.wrong.size() == best.wrong.size():
		is_better = ContentStudy.is_shorter(order, best.order)
	if is_better:
		miss.order = order
		study.closest = miss


func _try_wish() -> void:
	var wish := _wishes[_next_wish]
	if _next_try == 0:
		study.wishes[wish.key()] = false
	var asked := wish.asked_of(study.shapes)
	while _next_try < _rows.size() and asked != null:
		var order := _rows[_next_try]
		_next_try += 1
		if not wish.takes(order.essence) or not asked.wanted.all(order.allows):
			continue
		if (
			(asked.wanted.size() < 2 and asked.heat == EnchantingWish.Heat.ANY)
			or DesignSolver.solve_row(order.essence, asked, order.reagents) != null
		):
			study.wishes[wish.key()] = true
			break
		return
	_next_wish += 1
	_next_try = 0


func _binding_of(order: StudiedOrder) -> Binding:
	var key := _key_of(order)
	if not _bindings.has(key):
		_bindings[key] = Binding.grown(order.essence, order.reagents)
	return _bindings[key]


func _places_of(shape: EnchantmentShape, order: StudiedOrder) -> Array:
	var key := "%s|%s" % [_key_of(order), _signatures[shape]]
	if not _places.has(key):
		var board := EnchantingBoard.new(order.essence, [])
		board.binding = _binding_of(order)
		var out: Array[Array] = []
		for p in board.placements(shape, true):
			out.append(p.threads())
		_places[key] = out
	return _places[key]


func _key_of(order: StudiedOrder) -> String:
	var parts: PackedStringArray = [_signatures[order.essence]]
	for reagent in order.reagents:
		parts.append(_signatures[reagent])
	return "+".join(parts)


## Whether both can be drawn without using the same thread twice
func _fit_together(mine: Array, theirs: Array) -> bool:
	for a: Array in mine:
		for b: Array in theirs:
			if not a.any(func(t: Vector4i) -> bool: return t in b):
				return true
	return false


func _most_wells(binding: Binding, element: NodeType) -> int:
	var out := 0
	for triangle in binding.triangles():
		for cell in triangle:
			if binding.nodes[Vector2i(cell)] == element:
				out += 1
				break
	return out


func _cost(row: Array[ReagentDefinition]) -> int:
	var out := 0
	for reagent in row:
		if not _prices.has(reagent.id):
			return -1
		out += _prices[reagent.id]
	return out
