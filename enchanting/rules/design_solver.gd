@tool
class_name DesignSolver
extends RefCounted

## Finds a way to put enchantments on an essence. Used by tests and bots, and to check that
## what people ask for can be made.


## Every row of reagents an essence can take, shortest first
static func rows(essence: EssenceDefinition, reagents: Array[ReagentDefinition]) -> Array[Array]:
	var out: Array[Array] = []
	var last: Array[Array] = [[]]
	for length in essence.max_reagents:
		var longer: Array[Array] = []
		for row in last:
			for reagent in reagents:
				longer.append(row + [reagent])
		out.append_array(longer)
		last = longer
	return out


## A design that meets a wish, using only `stock` (reagent to how many; a missing one is none),
## or null. The item is made of `essence`.
static func solve(
	essence: EssenceDefinition, wish: EnchantingWish, stock: Dictionary[ReagentDefinition, int]
) -> EnchantingDesign:
	var reagents: Array[ReagentDefinition] = stock.keys()
	for untyped_row in rows(essence, reagents):
		var row: Array[ReagentDefinition] = []
		row.assign(untyped_row)
		var cost := EnchantingDesign.count(row)
		if cost.keys().any(func(r: ReagentDefinition) -> bool: return cost[r] > stock[r]):
			continue
		var design := solve_row(essence, wish, row)
		if design != null:
			return design
	return null


## A design that meets a wish on exactly this row of reagents, or null
static func solve_row(
	essence: EssenceDefinition, wish: EnchantingWish, row: Array[ReagentDefinition]
) -> EnchantingDesign:
	var board := EnchantingBoard.new(essence, wish.wanted)
	board.reagents = row
	board.binding = Binding.grown(essence, row)
	# The largest have the fewest places to go, so they go first
	var order := wish.wanted.duplicate()
	order.sort_custom(
		func(a: EnchantmentShape, b: EnchantmentShape) -> bool:
			return a.cells.size() > b.cells.size()
	)
	if wish.heat == EnchantingWish.Heat.HEATED:
		# Spare threads are free, so the hottest it can get is with every one of them drawn
		for a in board.binding.nodes:
			for b in board.binding.nodes:
				if Hex.distance(a, b) == 1:
					board.threads[Binding.thread(a, b)] = true
	if not _place_rest(board, wish, order, {}):
		return null
	return board.to_design()


static func _place_rest(
	board: EnchantingBoard,
	wish: EnchantingWish,
	left: Array[EnchantmentShape],
	used: Dictionary[Vector4i, bool]
) -> bool:
	if left.is_empty():
		return wish.problem_with(board.to_design()).is_empty()
	for p in board.placements(left[0], true):
		var lines := p.threads()
		if lines.any(func(t: Vector4i) -> bool: return used.has(t)):
			continue
		var now_used := used.duplicate()
		for t in lines:
			now_used[t] = true
		board.placed.append(p)
		if _place_rest(board, wish, left.slice(1), now_used):
			return true
		board.placed.erase(p)
	return false
