class_name ShapeState
extends RefCounted

## How one enchantment is doing on the board now, as its card shows it

var shape: EnchantmentShape
var is_on_board := false
## How many of its threads are drawn, where it is furthest along
var drawn := 0
var total := 0
## Why it can't be drawn, or "" if it can
var problem := ""
## None of the reagents the player has can make it on this item, in any order
var is_impossible := false
## It would fit if other enchantments weren't there
var is_crowded_out := false
## Some row of the player's reagents is known to hold it
var is_possible := false
## A reagent is in, so there is something to say
var has_board := false


static func of(
	new_shape: EnchantmentShape, finder: PlacementFinder, search: MakeableSearch
) -> ShapeState:
	var out := ShapeState.new()
	out.shape = new_shape
	out.total = new_shape.links.size()
	out.has_board = not finder.board.binding.nodes.is_empty()
	out.is_on_board = finder.is_on_board(new_shape)
	var progress := finder.progress(new_shape)
	out.drawn = maxi(progress, 0)
	if progress < 0:
		out.problem = finder.why_not(new_shape)
		out.is_crowded_out = finder.is_crowded_out(new_shape)
	out.is_possible = search.answer(new_shape) == MakeableSearch.Answer.YES
	out.is_impossible = search.answer(new_shape) == MakeableSearch.Answer.NO
	if out.is_impossible:
		out.problem = (
			"None of your reagents can make %s on %s. Another reagent or another material might."
			% [new_shape.display_name, finder.board.essence.display_name.to_lower()]
		)
	return out


func fits() -> bool:
	return has_board and problem.is_empty()


func short_text() -> String:
	if is_on_board:
		return "Done"
	if is_impossible:
		return "Needs other reagents"
	if not has_board:
		return "%d threads" % total
	if not problem.is_empty():
		return "Doesn’t fit yet"
	if drawn == 0:
		return "Fits: %d threads" % total
	return "%d of %d threads" % [drawn, total]
