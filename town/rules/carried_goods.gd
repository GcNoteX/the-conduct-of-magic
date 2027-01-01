class_name CarriedGoods
extends Resource

## One thing in the bag: a stack of goods, or a single item that may be enchanted

@export var goods: GoodsDefinition
@export var count: int = 1
## How it was enchanted, or null if it's plain
@export var design: EnchantingDesign


static func create(new_goods: GoodsDefinition, new_count: int = 1) -> CarriedGoods:
	var out := CarriedGoods.new()
	out.goods = new_goods
	out.count = new_count
	return out


func can_be_enchanted() -> bool:
	return goods.essence != null and design == null


func describe() -> String:
	if design == null:
		return goods.display_name
	var names: PackedStringArray = []
	for shape in design.shapes():
		names.append(shape.display_name)
	for t in design.traits:
		names.append(t.display_name)
	return "%s with %s" % [goods.display_name, ", ".join(names)]
