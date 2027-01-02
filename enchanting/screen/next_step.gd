class_name NextStep
extends RefCounted

## The one sentence that says what the player could do next


static func text(
	board: EnchantingBoard,
	states: Dictionary[EnchantmentShape, ShapeState],
	picked: EnchantmentShape,
	is_waiting: bool
) -> String:
	if picked != null and states.has(picked) and states[picked].is_impossible:
		return states[picked].problem
	if not states.is_empty() and states.values().all(_is_impossible):
		return (
			"None of your reagents can make anything you know on %s."
			% board.essence.display_name.to_lower()
		)
	if board.reagents.is_empty():
		return "Insert a reagent to grow a binding to draw on."
	if is_waiting:
		return "Click the next node to draw a thread to it, or right-click to stop."
	if picked != null and states.has(picked):
		var state := states[picked]
		if not state.problem.is_empty():
			return state.problem + _advice_for(state, board)
		return "%s: %s." % [picked.display_name, _threads_left(state)]
	if not board.can_enchant() and board.threads.is_empty():
		var fitting: PackedStringArray = []
		for shape in states:
			if states[shape].fits():
				fitting.append(shape.display_name)
		if fitting.is_empty():
			return "Nothing you know fits here." + _reagent_advice(board)
		return "Drag from node to node to draw %s." % " or ".join(fitting)
	var nearest: ShapeState = null
	if not board.threads.is_empty():
		for shape in states:
			var state := states[shape]
			if state.fits() and not state.is_on_board and state.drawn > 0:
				if nearest == null or _share(state) > _share(nearest):
					nearest = state
	if nearest != null:
		return "Nearest: %s, %s." % [nearest.shape.display_name, _threads_left(nearest)]
	if board.can_enchant():
		return "Press Enchant when you’re done, or draw another."
	return "Pick an enchantment to see where it fits."


static func _is_impossible(state: ShapeState) -> bool:
	return state.is_impossible


static func _advice_for(state: ShapeState, board: EnchantingBoard) -> String:
	if state.is_possible and not state.is_crowded_out:
		return " Other reagents you have, or another order, can do it."
	return _reagent_advice(board)


static func _reagent_advice(board: EnchantingBoard) -> String:
	if board.can_insert():
		return " Try another reagent."
	return " Take a reagent out and try another."


static func _threads_left(state: ShapeState) -> String:
	var left := state.total - state.drawn
	if state.drawn == 0:
		return "%d threads to draw" % left
	return "1 more thread" if left == 1 else "%d more threads" % left


static func _share(state: ShapeState) -> float:
	return float(state.drawn) / state.total
