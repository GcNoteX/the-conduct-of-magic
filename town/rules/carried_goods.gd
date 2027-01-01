@tool
class_name CarriedGoods
extends Resource

## One thing in the bag: a stack of goods, or a single item that may be enchanted

@export var goods: GoodsDefinition
@export var count: int = 1
## How it was enchanted, or null if it's plain
@export var design: EnchantingDesign
## What was started on it and put away, or null. TownSession keeps it up to date.
@export var draft: EnchantingDraft


static func create(new_goods: GoodsDefinition, new_count: int = 1) -> CarriedGoods:
	var out := CarriedGoods.new()
	out.goods = new_goods
	out.count = new_count
	return out


func can_be_enchanted() -> bool:
	return goods.essence != null


func describe() -> String:
	if design == null:
		return goods.display_name
	return "%s with %s" % [goods.display_name, enchantments_text()]


## What it is and what its traits mean, for a tooltip
func explain() -> String:
	var lines: PackedStringArray = [describe()]
	if design != null:
		for t in design.traits:
			lines.append(t.explain())
	return "\n".join(lines)


## The names of what is on it, or nothing if it's plain
func enchantments_text() -> String:
	if design == null:
		return ""
	var names: PackedStringArray = []
	for shape in design.shapes():
		names.append(shape.display_name)
	for t in design.traits:
		names.append(t.display_name)
	return ", ".join(names)
