@tool
class_name QuenchRule
extends EssenceRule

## Nodes of one type turn into another when they sit beside a third, such as fire going out
## beside water

@export var changes: NodeType
@export var beside: NodeType
@export var into: NodeType


func apply(nodes: Dictionary[Vector2i, NodeType]) -> Dictionary[Vector2i, NodeType]:
	var out := nodes.duplicate()
	for cell in nodes:
		if nodes[cell] != changes:
			continue
		for next in Hex.neighbours(cell):
			if nodes.get(next) == beside:
				out[cell] = into
				break
	return out
