class_name VillageWorkbench
extends RefCounted

## The workbench of the uncle's shop: what is in the jars and on the shelf, the work that is half
## done, and putting an enchantment on what somebody brought

signal changed

var village: VillageDefinition
var run: VillageRun
var _boards: Dictionary[ShopOrder, EnchantingBoard] = {}


func _init(new_village: VillageDefinition, new_run: VillageRun) -> void:
	village = new_village
	run = new_run


## Whether there is something to enchant for them
func has_item_for(order: ShopOrder) -> bool:
	return order.brings_item or item_count(order.goods) > 0


func item_count(goods: GoodsDefinition) -> int:
	return run.items.get(goods.id, 0)


func reagent_count(reagent: ReagentDefinition) -> int:
	return run.reagents.get(reagent.id, 0)


func reagents() -> Array[ReagentDefinition]:
	return village.start_reagents.keys()


func reagent_stock() -> Dictionary[ReagentDefinition, int]:
	var out: Dictionary[ReagentDefinition, int] = {}
	for reagent in reagents():
		out[reagent] = reagent_count(reagent)
	return out


func board_for(order: ShopOrder) -> EnchantingBoard:
	if not _boards.has(order):
		var board := EnchantingBoard.new(order.goods.essence, run.shapes.duplicate())
		_boards[order] = board
		if order.draft != null:
			order.draft.lay_on(board)
		# Weak, or the board would keep itself in memory for good
		var watched: WeakRef = weakref(board)
		board.changed.connect(
			func() -> void: order.draft = EnchantingDraft.of(watched.get_ref() as EnchantingBoard)
		)
	var out := _boards[order]
	# Reagents may have gone into something else since
	for i in range(out.reagents.size() - 1, -1, -1):
		var needed := EnchantingDesign.count(out.reagents)
		if needed[out.reagents[i]] > reagent_count(out.reagents[i]):
			out.take_out(i)
	return out


## Enchants what somebody brought, if the design has what was asked for. Returns what is wrong,
## or nothing if it's done.
func enchant(order: ShopOrder, design: EnchantingDesign) -> String:
	if order.shape not in design.shapes():
		return "It needs %s on it." % order.shape.display_name
	if not has_item_for(order):
		return "You don’t have %s." % order.goods.counted(1)
	var cost := design.cost()
	for reagent in cost:
		if cost[reagent] > reagent_count(reagent):
			return "You don’t have enough %s." % reagent.display_name.to_lower()
	for reagent in cost:
		run.reagents[reagent.id] -= cost[reagent]
	if not order.brings_item:
		run.items[order.goods.id] -= 1
	order.design = design
	order.draft = null
	_boards.erase(order)
	var is_same := func(d: EnchantingDesign) -> bool: return d.same_result(design)
	if not run.designs.any(is_same):
		run.designs.append(design)
	changed.emit()
	return ""


## Sets half-done work up again, for when there is something new to draw
func set_up_again() -> void:
	_boards.clear()
