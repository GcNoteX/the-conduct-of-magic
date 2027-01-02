@tool
class_name TownBag
extends Resource

## What the player carries. It has a fixed number of slots, and big things take more than one.

const SLOTS := 8

@export var contents: Array[CarriedGoods] = []


func used_slots() -> int:
	return contents.reduce(func(sum: int, c: CarriedGoods) -> int: return sum + c.goods.slots, 0)


func has_room_for(goods: GoodsDefinition, count: int = 1) -> bool:
	var spare := 0
	for c in contents:
		if c.goods == goods and c.design == null:
			spare += goods.stack - c.count
	var new_stacks := ceili(maxi(count - spare, 0) / float(goods.stack))
	return used_slots() + new_stacks * goods.slots <= SLOTS


func add(goods: GoodsDefinition, count: int = 1) -> void:
	for c in contents:
		if c.goods == goods and c.design == null and c.count < goods.stack:
			var more := mini(goods.stack - c.count, count)
			c.count += more
			count -= more
	while count > 0:
		var size := mini(goods.stack, count)
		contents.append(CarriedGoods.create(goods, size))
		count -= size


## How many plain ones are in the bag
func count_of(goods: GoodsDefinition) -> int:
	var out := 0
	for c in contents:
		if c.goods == goods and c.design == null:
			out += c.count
	return out


func take(goods: GoodsDefinition, count: int = 1) -> void:
	for i in range(contents.size() - 1, -1, -1):
		var c := contents[i]
		if c.goods != goods or c.design != null or count < 1:
			continue
		var some := mini(c.count, count)
		c.count -= some
		count -= some
		if c.count < 1:
			contents.remove_at(i)


func reagents() -> Dictionary[ReagentDefinition, int]:
	var out: Dictionary[ReagentDefinition, int] = {}
	for c in contents:
		if c.goods.reagent != null:
			out[c.goods.reagent] = out.get(c.goods.reagent, 0) + c.count
	return out


func take_reagents(cost: Dictionary[ReagentDefinition, int]) -> void:
	for c: CarriedGoods in contents.duplicate():
		if c.goods.reagent == null or cost.get(c.goods.reagent, 0) < 1:
			continue
		var some := mini(c.count, cost[c.goods.reagent])
		cost[c.goods.reagent] -= some
		c.count -= some
		if c.count < 1:
			contents.erase(c)
