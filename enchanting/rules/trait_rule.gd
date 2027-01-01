@tool
class_name TraitRule
extends Resource

## A trait an item comes out with when enough wells of one element are lit, such as Heated.
## A well is a triangle touching that element, lit once a thread reaches all three of its nodes.

@export var id: StringName = &""
@export var display_name: String = ""
@export var element: NodeType
@export var wells_needed: int = 7
