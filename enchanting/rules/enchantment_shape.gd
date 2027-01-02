@tool
class_name EnchantmentShape
extends Resource

## An enchantment to draw: nodes of given types joined by threads, and how it looks when finished

const TURNS := 12

@export var id: StringName = &""
@export var display_name: String = ""
## What it does to an item, in a few words
@export var summary: String = ""
@export var cells: Array[Vector2i] = []
## The type each cell needs, in the same order. NodeType.ANY takes any.
@export var types: Array[NodeType] = []
## Pairs of cells, by their place in `cells`
@export var links: Array[Vector2i] = []

@export_group("Look")
@export var colour: Color = Color.WHITE
@export var glow: Color = Color.WHITE
## Drawn along each thread, which runs from (0, 0) to (1, 0)
@export var link_art: StrokeArt
## Drawn at loose ends, pointing along +x
@export var end_art: StrokeArt
## Drawn around a node, by its type
@export var frame_art: Dictionary[NodeType, StrokeArt] = {}
## Drawn in the middle of the shape, if it has one
@export var heart_art: StrokeArt
## Give corners an ending too, for closed shapes
@export var ends_on_corners: bool = false


## The cells laid one of 12 ways: six turns, then the same six flipped
func turned(turn: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for cell in cells:
		out.append(Hex.rotate(Vector2i(cell.y, cell.x) if turn >= 6 else cell, turn % 6))
	return out


## Whether a node of `type` will do for the cell at `index`
func accepts(index: int, type: NodeType) -> bool:
	return type != null and (types[index] == type or types[index].id == NodeType.ANY)
