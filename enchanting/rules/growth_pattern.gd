@tool
@abstract class_name GrowthPattern
extends Resource

## How a reagent adds nodes to a binding. Each reagent grows from everything already there.

## The type given to nodes that carry no element
@export var plain: NodeType

## The nodes this adds to `nodes` (cell to NodeType). Cells already in `nodes` keep their type.
@abstract func grow(nodes: Dictionary[Vector2i, NodeType]) -> Dictionary[Vector2i, NodeType]


## The nodes this gives when it is the first reagent: it grows around a plain node in the middle
func begin() -> Dictionary[Vector2i, NodeType]:
	var out: Dictionary[Vector2i, NodeType] = {Vector2i.ZERO: plain}
	out.merge(grow(out))
	return out


## Every cell of `nodes`, plus the holes they close in
static func filled(nodes: Dictionary[Vector2i, NodeType]) -> Dictionary[Vector2i, bool]:
	var reach := 1
	for cell in nodes:
		reach = maxi(reach, Hex.distance(Vector2i.ZERO, cell) + 1)
	# Walk in from outside; whatever can't be reached is part of the shape
	var outside: Dictionary[Vector2i, bool] = {}
	var todo: Array[Vector2i] = [Vector2i(reach, 0)]
	outside[todo[0]] = true
	while not todo.is_empty():
		for next in Hex.neighbours(todo.pop_back()):
			if outside.has(next) or nodes.has(next):
				continue
			if Hex.distance(Vector2i.ZERO, next) > reach:
				continue
			outside[next] = true
			todo.append(next)
	var out: Dictionary[Vector2i, bool] = {}
	for q in range(-reach, reach + 1):
		for r in range(-reach, reach + 1):
			var cell := Vector2i(q, r)
			if Hex.distance(Vector2i.ZERO, cell) <= reach and not outside.has(cell):
				out[cell] = true
	return out


## The cells touching a shape from outside
static func rim(shape: Dictionary[Vector2i, bool]) -> Array[Vector2i]:
	var out: Dictionary[Vector2i, bool] = {}
	for cell in shape:
		for next in Hex.neighbours(cell):
			if not shape.has(next):
				out[next] = true
	return out.keys()


static func touching(cell: Vector2i, shape: Dictionary[Vector2i, bool]) -> Array[Vector2i]:
	return Hex.neighbours(cell).filter(func(next: Vector2i) -> bool: return shape.has(next))


## Gives every other cell of a ring `element`, going round from the right, and the rest `plain`
func alternate(ring: Array[Vector2i], element: NodeType) -> Dictionary[Vector2i, NodeType]:
	var order := ring.duplicate()
	order.sort_custom(_goes_first)
	var out: Dictionary[Vector2i, NodeType] = {}
	for i in order.size():
		out[order[i]] = element if i % 2 == 0 else plain
	return out


static func _goes_first(a: Vector2i, b: Vector2i) -> bool:
	var angle_a := snappedf(fposmod(Binding.to_point(a).angle(), TAU), 0.000001)
	var angle_b := snappedf(fposmod(Binding.to_point(b).angle(), TAU), 0.000001)
	if angle_a != angle_b:
		return angle_a < angle_b
	return Hex.distance(Vector2i.ZERO, a) < Hex.distance(Vector2i.ZERO, b)
