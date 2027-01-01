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
## A reagent is in, so there is something to say
var has_board := false


static func of(new_shape: EnchantmentShape, finder: PlacementFinder) -> ShapeState:
	var out := ShapeState.new()
	out.shape = new_shape
	out.total = new_shape.links.size()
	out.has_board = not finder.board.binding.nodes.is_empty()
	out.is_on_board = finder.is_on_board(new_shape)
	var progress := finder.progress(new_shape)
	out.drawn = maxi(progress, 0)
	if progress < 0:
		out.problem = finder.why_not(new_shape)
	return out


func fits() -> bool:
	return has_board and problem.is_empty()


func short_text() -> String:
	if is_on_board:
		return "Done"
	if not has_board:
		return "%d threads" % total
	if not problem.is_empty():
		return "Doesn’t fit yet"
	if drawn == 0:
		return "Fits: %d threads" % total
	return "%d of %d threads" % [drawn, total]
