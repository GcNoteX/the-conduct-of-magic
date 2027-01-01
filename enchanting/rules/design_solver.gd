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


## A design with all of `wanted`, using only `stock` (reagent to how many; a missing one is none),
## or null
static func solve(
	essence: EssenceDefinition,
	wanted: Array[EnchantmentShape],
	stock: Dictionary[ReagentDefinition, int]
) -> EnchantingDesign:
	var reagents: Array[ReagentDefinition] = stock.keys()
	for untyped_row in rows(essence, reagents):
		var row: Array[ReagentDefinition] = []
		row.assign(untyped_row)
		var cost := EnchantingDesign.count(row)
		if cost.keys().any(func(r: ReagentDefinition) -> bool: return cost[r] > stock[r]):
			continue
		var design := solve_row(essence, wanted, row)
		if design != null:
			return design
	return null


## A design with all of `wanted` on exactly this row of reagents, or null
static func solve_row(
	essence: EssenceDefinition, wanted: Array[EnchantmentShape], row: Array[ReagentDefinition]
) -> EnchantingDesign:
	var board := EnchantingBoard.new(essence, wanted)
	board.reagents = row
	board.binding = Binding.grown(essence, row)
	# The largest have the fewest places to go, so they go first
	var order := wanted.duplicate()
	order.sort_custom(
		func(a: EnchantmentShape, b: EnchantmentShape) -> bool:
			return a.cells.size() > b.cells.size()
	)
	if not _place_rest(board, order, {}):
		return null
	return board.to_design()


static func _place_rest(
	board: EnchantingBoard, left: Array[EnchantmentShape], used: Dictionary[Vector4i, bool]
) -> bool:
	if left.is_empty():
		return true
	for p in board.placements(left[0], true):
		var lines := p.threads()
		if lines.any(func(t: Vector4i) -> bool: return used.has(t)):
			continue
		var now_used := used.duplicate()
		for t in lines:
			now_used[t] = true
		board.placed.append(p)
		if _place_rest(board, left.slice(1), now_used):
			return true
		board.placed.erase(p)
	return false
