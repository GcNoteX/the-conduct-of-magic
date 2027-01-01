@tool
class_name NearMiss
extends RefCounted

## The place on a binding where an enchantment almost fits, and which nodes there are wrong

var order: StudiedOrder
var placed: PlacedEnchantment
## The nodes of another type than the enchantment needs
var wrong: Array[Vector2i] = []

## How many wrong nodes there are of each pair, by what it says about them
var _pairs: Dictionary[String, int] = {}


## The place with the fewest wrong nodes, or null if not even the outline fits
static func on(binding: Binding, shape: EnchantmentShape) -> NearMiss:
	var board := EnchantingBoard.new(null, [])
	board.binding = binding
	var out: NearMiss = null
	for p in board.placements(shape, false):
		var found: Array[Vector2i] = []
		var cells := p.cells()
		for i in cells.size():
			if not shape.accepts(i, binding.nodes[cells[i]]):
				found.append(cells[i])
		if out == null or found.size() < out.wrong.size():
			out = NearMiss.new()
			out.placed = p
			out.wrong = found
	if out != null:
		out._name_pairs(binding)
	return out


## Such as "It needs fire where plain mana grows, and water where fire grows (2 nodes)."
func describe() -> String:
	var parts: PackedStringArray = []
	for pair in _pairs:
		parts.append(pair + (" (%d nodes)" % _pairs[pair] if _pairs[pair] > 1 else ""))
	return "It needs %s." % PlainWords.list(parts)


func _name_pairs(binding: Binding) -> void:
	var cells := placed.cells()
	for cell in wrong:
		var needed := placed.shape.types[cells.find(cell)].display_name.to_lower()
		var pair := "%s where %s grows" % [needed, binding.nodes[cell].display_name.to_lower()]
		_pairs[pair] = _pairs.get(pair, 0) + 1
