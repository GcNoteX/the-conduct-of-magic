@tool
class_name WantedGoods
extends Resource

## What somebody wants brought or sold to them. It can be exact, such as an iron ring, or loose,
## such as anything to wear that burns.

## Exactly this, or null if other things will do
@export var goods: GoodsDefinition
## The kinds of item that will do, if `goods` is null. None means any item.
@export var kinds: Array[GoodsDefinition.Kind] = []
@export var count: int = 1
## What has to be done to the item, or null for plain goods
@export var wish: EnchantingWish


func is_right_kind(offered: GoodsDefinition) -> bool:
	if goods != null:
		return offered == goods
	return offered.essence != null and (kinds.is_empty() or offered.kind in kinds)


## Whether something in the bag will do, ignoring how many
func is_met_by(carried: CarriedGoods) -> bool:
	if not is_right_kind(carried.goods):
		return false
	if wish == null:
		return carried.design == null
	return wish.problem_with(carried.design).is_empty()


func describe() -> String:
	var out := kinds_text()
	if goods != null:
		out = goods.counted(count)
	elif wish != null and wish.essence != null:
		out += " made of %s," % wish.essence.display_name.to_lower()
	if wish != null:
		out += " with " + wish.describe()
	return out[0].to_upper() + out.substr(1)


## The kinds of item that will do, such as "a ring or an amulet"
func kinds_text() -> String:
	if kinds.is_empty():
		return "anything"
	var names: PackedStringArray = []
	for kind in kinds:
		names.append(GoodsDefinition.KIND_NAMES[kind])
	return " or ".join(names)
