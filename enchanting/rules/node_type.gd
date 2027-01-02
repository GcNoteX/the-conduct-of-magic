@tool
class_name NodeType
extends Resource

## A kind of node on a binding, such as fire, water or plain mana, and how it is drawn.
## Shapes are measured in threads: one thread is 1 long, and y points down.

## The id of the one that stands for any type in an enchantment. It never grows on a binding.
const ANY := &"any"

@export var id: StringName = &""
@export var display_name: String = ""
## The tile's outline, and the rune on it while it waits
@export var colour: Color = Color.WHITE
## The bright middle of the rune once an enchantment uses it
@export var glow: Color = Color.WHITE
## The small tile with flattened corners
@export var tile: PackedVector2Array = []
## A slightly larger tile that hides the threads behind it
@export var backing: PackedVector2Array = []
@export var rune: StrokeArt
