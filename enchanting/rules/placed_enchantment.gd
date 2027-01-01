@tool
class_name PlacedEnchantment
extends Resource

## A finished enchantment lying on a binding

@export var shape: EnchantmentShape
@export var turn: int = 0
## Where the shape's (0, 0) cell lies
@export var origin: Vector2i = Vector2i.ZERO


static func create(
	new_shape: EnchantmentShape, new_turn: int, new_origin: Vector2i
) -> PlacedEnchantment:
	var out := PlacedEnchantment.new()
	out.shape = new_shape
	out.turn = new_turn
	out.origin = new_origin
	return out


func cells() -> Array[Vector2i]:
	var out := shape.turned(turn)
	for i in out.size():
		out[i] += origin
	return out


func threads() -> Array[Vector4i]:
	var at := cells()
	var out: Array[Vector4i] = []
	for link in shape.links:
		out.append(Binding.thread(at[link.x], at[link.y]))
	return out


## Whether every node it needs is there, with the right rune
func matches(nodes: Dictionary[Vector2i, NodeType]) -> bool:
	var at := cells()
	for i in at.size():
		if not shape.accepts(i, nodes.get(at[i])):
			return false
	return true
