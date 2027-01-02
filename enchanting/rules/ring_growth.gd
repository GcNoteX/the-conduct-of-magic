@tool
class_name RingGrowth
extends GrowthPattern

## Adds a full ring around everything there, every other node its element

@export var element: NodeType


## On its own it is a ring around an empty middle
func begin() -> Dictionary[Vector2i, NodeType]:
	var middle: Dictionary[Vector2i, bool] = {Vector2i.ZERO: true}
	return alternate(rim(middle), element)


func grow(nodes: Dictionary[Vector2i, NodeType]) -> Dictionary[Vector2i, NodeType]:
	return alternate(rim(filled(nodes)), element)
