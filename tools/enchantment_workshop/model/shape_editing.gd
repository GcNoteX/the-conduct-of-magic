@tool
class_name ShapeEditing
extends RefCounted

## The changes the drawing board makes to an enchantment. Cells that stay keep their place in the
## lists, so a small change is a small change in the file too.


static func has_thread(shape: EnchantmentShape, a: Vector2i, b: Vector2i) -> bool:
	return _link_at(shape, a, b) >= 0


## Draws a thread between two cells. Cells that weren't part of the shape join it as `type`.
static func add_thread(shape: EnchantmentShape, a: Vector2i, b: Vector2i, type: NodeType) -> void:
	if Hex.distance(a, b) != 1 or has_thread(shape, a, b):
		return
	var at: Array[int] = []
	for cell: Vector2i in [a, b]:
		if cell not in shape.cells:
			shape.cells.append(cell)
			shape.types.append(type)
			EnchantmentLook.frame_every_type(shape)
		at.append(shape.cells.find(cell))
	shape.links.append(Vector2i(at.min(), at.max()))


## Takes a thread away, and any cell that no thread reaches any more
static func remove_thread(shape: EnchantmentShape, a: Vector2i, b: Vector2i) -> void:
	var at := _link_at(shape, a, b)
	if at < 0:
		return
	shape.links.remove_at(at)
	for cell: Vector2i in [a, b]:
		var index := shape.cells.find(cell)
		if not shape.links.any(func(l: Vector2i) -> bool: return l.x == index or l.y == index):
			_remove_cell(shape, index)


static func set_type(shape: EnchantmentShape, cell: Vector2i, type: NodeType) -> void:
	var index := shape.cells.find(cell)
	if index >= 0:
		shape.types[index] = type
		EnchantmentLook.frame_every_type(shape)


## Turns it a sixth of the way round, or flips it, about its first cell
static func turn(shape: EnchantmentShape, turn_by: int) -> void:
	var first := shape.cells[0]
	var turned := shape.turned(turn_by)
	for i in turned.size():
		shape.cells[i] = turned[i] - turned[0] + first


static func clear(shape: EnchantmentShape) -> void:
	shape.cells.clear()
	shape.types.clear()
	shape.links.clear()


## Whether every cell can be reached from every other along its threads
static func is_one_piece(shape: EnchantmentShape) -> bool:
	if shape.cells.is_empty():
		return true
	var reached: Dictionary[int, bool] = {0: true}
	for i in shape.links.size():
		for link in shape.links:
			if reached.has(link.x) or reached.has(link.y):
				reached[link.x] = true
				reached[link.y] = true
	return reached.size() == shape.cells.size()


static func _link_at(shape: EnchantmentShape, a: Vector2i, b: Vector2i) -> int:
	var at_a := shape.cells.find(a)
	var at_b := shape.cells.find(b)
	if at_a < 0 or at_b < 0:
		return -1
	return maxi(shape.links.find(Vector2i(at_a, at_b)), shape.links.find(Vector2i(at_b, at_a)))


static func _remove_cell(shape: EnchantmentShape, index: int) -> void:
	shape.cells.remove_at(index)
	shape.types.remove_at(index)
	for i in shape.links.size():
		var link := shape.links[i]
		shape.links[i] = Vector2i(link.x - int(link.x > index), link.y - int(link.y > index))
