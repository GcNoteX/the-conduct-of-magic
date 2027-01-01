@tool
class_name ShapeCompare
extends RefCounted

## Compares two enchantments the way the board would: however they are turned or flipped


## Whether they are the same shape. With `typed` off, only the threads have to match.
static func same(a: EnchantmentShape, b: EnchantmentShape, typed: bool = true) -> bool:
	return (
		a.cells.size() == b.cells.size()
		and a.links.size() == b.links.size()
		and _lies_in(a, b, typed)
	)


## Whether finishing `big` takes in a finished `small`: all of its threads are in there, with
## nodes that suit both
static func contains(big: EnchantmentShape, small: EnchantmentShape) -> bool:
	return small.links.size() < big.links.size() and _lies_in(small, big, true)


static func _lies_in(small: EnchantmentShape, big: EnchantmentShape, typed: bool) -> bool:
	if small.cells.is_empty() or small.cells.size() > big.cells.size():
		return false
	var spots: Dictionary[Vector2i, int] = {}
	for i in big.cells.size():
		spots[big.cells[i]] = i
	var lines: Dictionary[Vector4i, bool] = {}
	for link in big.links:
		lines[Binding.thread(big.cells[link.x], big.cells[link.y])] = true
	for turn in EnchantmentShape.TURNS:
		var cells := small.turned(turn)
		for anchor in big.cells:
			var shift := anchor - cells[0]
			if _fits(small, cells, shift, big, spots, typed) and _drawn(small, cells, shift, lines):
				return true
	return false


static func _fits(
	small: EnchantmentShape,
	cells: Array[Vector2i],
	shift: Vector2i,
	big: EnchantmentShape,
	spots: Dictionary[Vector2i, int],
	typed: bool
) -> bool:
	for i in cells.size():
		var at: int = spots.get(cells[i] + shift, -1)
		if at < 0:
			return false
		var mine := small.types[i]
		var theirs := big.types[at]
		var is_open := mine.id == NodeType.ANY or theirs.id == NodeType.ANY
		if typed and mine != theirs and not is_open:
			return false
	return true


static func _drawn(
	small: EnchantmentShape,
	cells: Array[Vector2i],
	shift: Vector2i,
	lines: Dictionary[Vector4i, bool]
) -> bool:
	for link in small.links:
		if not lines.has(Binding.thread(cells[link.x] + shift, cells[link.y] + shift)):
			return false
	return true
