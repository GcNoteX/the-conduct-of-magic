@tool
class_name TownWish
extends RefCounted

## Something a person in town asks for that has to be enchanted, and what it may be made of

var who: String = ""
## Where they ask, such as a stall or a quest
var where: String = ""
var wish: EnchantingWish
## The ids of the essences that will do. Empty means any.
var essence_ids: Array[StringName] = []


func key() -> String:
	return "%s|%s|%s" % [who, where, describe()]


func describe() -> String:
	return wish.describe()


func wants(shape_id: StringName) -> bool:
	return wish.wanted.any(func(s: EnchantmentShape) -> bool: return s.id == shape_id)


func takes(essence: EssenceDefinition) -> bool:
	return essence_ids.is_empty() or essence.id in essence_ids


## The same wish, asking for the enchantments as they are in `shapes`, or null if one is missing
func asked_of(shapes: Array[EnchantmentShape]) -> EnchantingWish:
	var out := EnchantingWish.new()
	out.heat = wish.heat
	for wanted in wish.wanted:
		for shape in shapes:
			if shape.id == wanted.id:
				out.wanted.append(shape)
	return out if out.wanted.size() == wish.wanted.size() else null
