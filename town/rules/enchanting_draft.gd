class_name EnchantingDraft
extends Resource

## Enchanting that was started and put away: the reagents laid out and what is drawn so far.
## The reagents are still in the bag until the item is enchanted.

@export var reagents: Array[ReagentDefinition] = []
@export var placed: Array[PlacedEnchantment] = []
## Threads that aren't part of a finished enchantment yet (see Binding.thread)
@export var threads: Array[Vector4i] = []


## What is on a board, or null if nothing is
static func of(board: EnchantingBoard) -> EnchantingDraft:
	if board.reagents.is_empty():
		return null
	var out := EnchantingDraft.new()
	out.reagents = board.reagents.duplicate()
	out.placed = board.placed.duplicate()
	out.threads = board.threads.keys()
	return out


## Puts everything back on an empty board, as far as it still fits
func lay_on(board: EnchantingBoard) -> void:
	var design := EnchantingDesign.new()
	design.reagents = reagents.slice(0, board.essence.max_reagents)
	design.placed = placed
	board.reopen(design)
	for enchantment in placed:
		if not enchantment.matches(board.binding.nodes):
			board.remove(enchantment)
	for thread in threads:
		var ends := Binding.thread_ends(thread)
		board.draw_thread(ends[0], ends[1])
