class_name PlacementFinder
extends RefCounted

## Works out where the enchantments the player knows could go on a board as it is now, how far
## along each one is, and why one doesn't fit. It only looks; it never changes the board.

## How much each of these counts when choosing where to suggest
const PER_THREAD := 100.0
const IF_PREFERRED := 50.0
const PER_SHAPE_LEFT_ROOM := 10.0

var board: EnchantingBoard

var _spots: Dictionary[EnchantmentShape, Array] = {}
var _outlines: Dictionary[EnchantmentShape, Array] = {}
## The binding those were worked out for. It changes whenever the reagents do.
var _binding: Binding


func _init(new_board: EnchantingBoard) -> void:
	board = new_board


## Everywhere a shape could still be drawn: the nodes match and no other enchantment is in the way
func spots(shape: EnchantmentShape) -> Array[PlacedEnchantment]:
	var out: Array[PlacedEnchantment] = []
	out.assign(_all_spots(shape).filter(_is_free))
	return out


## The likeliest of those: the one with the most threads drawn, then the one in `prefer`, then one
## that leaves room for the other enchantments, then the one nearest the middle. Null if it fits
## nowhere. Give a `turn` to look at only that way round.
func best_spot(
	shape: EnchantmentShape, turn: int = -1, prefer: PlacedEnchantment = null
) -> PlacedEnchantment:
	var best: PlacedEnchantment = null
	var best_score := -INF
	for p in spots(shape):
		if turn >= 0 and p.turn != turn:
			continue
		var score := drawn(p) * PER_THREAD - _middle_of(p).length()
		score += _room_left(p) * PER_SHAPE_LEFT_ROOM
		if prefer != null and p.turn == prefer.turn and p.origin == prefer.origin:
			score += IF_PREFERRED
		if score > best_score:
			best = p
			best_score = score
	return best


## The ways round it can lie and still be drawn, in order
func turns(shape: EnchantmentShape) -> Array[int]:
	var out: Array[int] = []
	for p in spots(shape):
		if p.turn not in out:
			out.append(p.turn)
	out.sort()
	return out


## The way round out of turns() that looks just like `turn`, or -1. Some shapes look the same
## flipped.
func turn_like(shape: EnchantmentShape, turn: int) -> int:
	var wanted := _look_of(shape, turn)
	for other in turns(shape):
		if _look_of(shape, other) == wanted:
			return other
	return -1


## How many threads are drawn where a shape is furthest along, or -1 if it fits nowhere
func progress(shape: EnchantmentShape) -> int:
	var there := board.claimed()
	there.merge(board.threads)
	var is_there := func(t: Vector4i) -> bool: return there.has(t)
	var out := -1
	for p in spots(shape):
		out = maxi(out, p.threads().filter(is_there).size())
	return out


## How many of its threads are there already
func drawn(p: PlacedEnchantment) -> int:
	return p.shape.links.size() - missing(p).size()


func missing(p: PlacedEnchantment) -> Array[Vector4i]:
	var claimed := board.claimed()
	return p.threads().filter(
		func(t: Vector4i) -> bool: return not board.threads.has(t) and not claimed.has(t)
	)


func is_on_board(shape: EnchantmentShape) -> bool:
	return board.placed.any(func(p: PlacedEnchantment) -> bool: return p.shape == shape)


## Where the outline fits with the fewest wrong nodes, for showing what is the matter
func nearest_miss(shape: EnchantmentShape) -> PlacedEnchantment:
	var best: PlacedEnchantment = null
	var fewest := INF
	_forget_if_regrown()
	if not _outlines.has(shape):
		_outlines[shape] = board.placements(shape, false)
	for p: PlacedEnchantment in _outlines[shape]:
		var score := wrong_nodes(p).size() * PER_THREAD + _middle_of(p).length()
		if _is_free(p) and score < fewest:
			best = p
			fewest = score
	return best


func wrong_nodes(p: PlacedEnchantment) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var cells := p.cells()
	for i in cells.size():
		if not p.shape.accepts(i, board.binding.nodes.get(cells[i])):
			out.append(cells[i])
	return out


## Whether it would fit if the other enchantments weren't there
func is_crowded_out(shape: EnchantmentShape) -> bool:
	return spots(shape).is_empty() and not _all_spots(shape).is_empty()


## Why a shape can't be drawn on the board now, in a sentence. "" if it can.
func why_not(shape: EnchantmentShape) -> String:
	if board.binding.nodes.is_empty():
		return "Insert a reagent first."
	if not spots(shape).is_empty():
		return ""
	if is_crowded_out(shape):
		var names: PackedStringArray = []
		for p in board.placed:
			if p.shape.display_name not in names:
				names.append(p.shape.display_name)
		return "%s has no room left beside %s." % [shape.display_name, " and ".join(names)]
	var have := count_types(board.binding.nodes.values())
	var need := count_types(shape.types)
	for type in need:
		if type.id == NodeType.ANY:
			continue
		if have.get(type, 0) < need[type]:
			return (
				"%s needs %d %s nodes, and this binding has %s."
				% [
					shape.display_name,
					need[type],
					type.display_name.to_lower(),
					str(have[type]) if have.has(type) else "none"
				]
			)
	if nearest_miss(shape) == null:
		return "The shape of %s doesn’t fit on this binding." % shape.display_name
	return "%s doesn’t fit: the crossed nodes are the wrong type." % shape.display_name


static func count_types(types: Array) -> Dictionary[NodeType, int]:
	var out: Dictionary[NodeType, int] = {}
	for type: NodeType in types:
		out[type] = out.get(type, 0) + 1
	return out


func _all_spots(shape: EnchantmentShape) -> Array:
	_forget_if_regrown()
	if not _spots.has(shape):
		_spots[shape] = board.placements(shape, true)
	return _spots[shape]


## Its threads and the types of its nodes, wherever it lies
func _look_of(shape: EnchantmentShape, turn: int) -> Array:
	var cells := shape.turned(turn)
	var corner := cells[0]
	for cell in cells:
		corner = corner.min(cell)
	var out: Array = []
	for i in cells.size():
		out.append([cells[i] - corner, shape.types[i].id])
	for link in shape.links:
		out.append([Binding.thread(cells[link.x] - corner, cells[link.y] - corner)])
	out.sort_custom(func(a: Array, b: Array) -> bool: return str(a) < str(b))
	return out


func _forget_if_regrown() -> void:
	if _binding != board.binding:
		_binding = board.binding
		_spots.clear()
		_outlines.clear()


## Whether the rules would let it wake up once drawn: it shares no thread with an enchantment
## already there, unless it takes in the whole of a smaller one
func _is_free(p: PlacedEnchantment) -> bool:
	var mine := p.threads()
	for other in board.placed:
		var theirs := other.threads()
		var shared := theirs.filter(func(t: Vector4i) -> bool: return t in mine).size()
		if shared > 0 and (shared < theirs.size() or theirs.size() >= mine.size()):
			return false
	return true


## How many of the other enchantments could still be drawn with this one there
func _room_left(p: PlacedEnchantment) -> int:
	var lines := p.threads()
	var misses := func(other: PlacedEnchantment) -> bool:
		return not other.threads().any(func(t: Vector4i) -> bool: return t in lines)
	var out := 0
	for shape in board.known:
		if shape != p.shape and not is_on_board(shape) and spots(shape).any(misses):
			out += 1
	return out


func _middle_of(p: PlacedEnchantment) -> Vector2:
	var out := Vector2.ZERO
	var cells := p.cells()
	for cell in cells:
		out += Binding.to_point(cell) / cells.size()
	return out
