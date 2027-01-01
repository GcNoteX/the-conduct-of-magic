@tool
@abstract class_name EssenceRule
extends Resource

## A special rule of an essence, applied to the binding once it has grown

@abstract func apply(nodes: Dictionary[Vector2i, NodeType]) -> Dictionary[Vector2i, NodeType]
