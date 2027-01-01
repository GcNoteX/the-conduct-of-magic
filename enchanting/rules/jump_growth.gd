@tool
class_name JumpGrowth
extends GrowthPattern

## Jumps one cell out and adds a plain ring there, tied back by a node at each corner. The cells
## it jumps over stay empty.


func grow(nodes: Dictionary[Vector2i, NodeType]) -> Dictionary[Vector2i, NodeType]:
	var shape := filled(nodes)
	var near := rim(shape)
	var wider := shape.duplicate()
	for cell in near:
		wider[cell] = true
	var out: Dictionary[Vector2i, NodeType] = {}
	for cell in rim(wider):
		out[cell] = plain
	for cell in near:
		if touching(cell, shape).size() == 1:
			out[cell] = plain
	return out
