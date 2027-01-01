@tool
class_name GapGrowth
extends GrowthPattern

## Puts its element in the gaps along the edge: cells that touch two or more nodes already there.
## First, it starts a ring around a plain node, every other node its element.

@export var element: NodeType


func begin() -> Dictionary[Vector2i, NodeType]:
	var middle: Dictionary[Vector2i, bool] = {Vector2i.ZERO: true}
	var out := alternate(rim(middle), element)
	out[Vector2i.ZERO] = plain
	return out


func grow(nodes: Dictionary[Vector2i, NodeType]) -> Dictionary[Vector2i, NodeType]:
	var shape := filled(nodes)
	var out: Dictionary[Vector2i, NodeType] = {}
	for cell in rim(shape):
		if touching(cell, shape).size() >= 2:
			out[cell] = element
	return out
