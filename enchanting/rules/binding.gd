@tool
class_name Binding
extends RefCounted

## The nodes grown by a row of reagents on an essence. It is never saved: the same reagents
## always grow the same binding.

var nodes: Dictionary[Vector2i, NodeType] = {}
## Which reagent in the row added each node, counting from 0
var added_by: Dictionary[Vector2i, int] = {}


static func grown(essence: EssenceDefinition, reagents: Array[ReagentDefinition]) -> Binding:
	var out := Binding.new()
	for i in reagents.size():
		var growth := reagents[i].growth
		out._add(growth.begin() if i == 0 else growth.grow(out.nodes), i)
	for rule in essence.rules:
		out.nodes = rule.apply(out.nodes)
	return out


## The thread between two cells, the same whichever way round they're given
static func thread(a: Vector2i, b: Vector2i) -> Vector4i:
	if b < a:
		return Vector4i(b.x, b.y, a.x, a.y)
	return Vector4i(a.x, a.y, b.x, b.y)


static func thread_ends(t: Vector4i) -> Array[Vector2i]:
	return [Vector2i(t.x, t.y), Vector2i(t.z, t.w)]


## Where a cell sits, with threads 1 long and y pointing down
static func to_point(cell: Vector2i) -> Vector2:
	return Vector2(cell.x + cell.y / 2.0, -cell.y * Hex.SQRT3 / 2.0)


## Every pair of neighbouring nodes
func all_threads() -> Array[Vector4i]:
	var out: Dictionary[Vector4i, bool] = {}
	for cell in nodes:
		for next in Hex.neighbours(cell):
			if nodes.has(next):
				out[thread(cell, next)] = true
	return out.keys()


## Every three nodes that touch each other
func triangles() -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for cell in nodes:
		for corner: Array in [[Vector2i(1, 0), Vector2i(0, 1)], [Vector2i(0, 1), Vector2i(-1, 1)]]:
			var b: Vector2i = cell + corner[0]
			var c: Vector2i = cell + corner[1]
			if nodes.has(b) and nodes.has(c):
				out.append(PackedVector2Array([cell, b, c]))
	return out


func _add(new_nodes: Dictionary[Vector2i, NodeType], by: int) -> void:
	for cell in new_nodes:
		if not nodes.has(cell):
			nodes[cell] = new_nodes[cell]
			added_by[cell] = by
