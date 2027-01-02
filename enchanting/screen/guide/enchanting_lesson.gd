class_name EnchantingLesson
extends RefCounted

## The steps that teach enchanting on the real screen, from the first reagent to pressing Enchant

const ROUND_A_NODE := 0.34

var _screen: EnchantingScreen


func _init(screen: EnchantingScreen) -> void:
	_screen = screen


func steps() -> Array[GuideStep]:
	return [
		GuideStep.new(_insert_text, _tray_rect, _has_board_to_use),
		GuideStep.new(
			func() -> String: return "Click a picture to see where that enchantment fits.",
			_card_rect,
			func() -> bool: return _screen.picked != null or _has_drawn()
		),
		GuideStep.new(
			func() -> String:
				return "Hold the mouse on a node and drag to the next one to draw a thread.",
			_thread_rect,
			_has_drawn
		),
		GuideStep.new(
			func() -> String: return "Draw every thread of the shape, and it lights up.",
			_shape_rect,
			func() -> bool: return _screen.board.can_enchant()
		),
		GuideStep.new(
			func() -> String: return "Press Enchant to finish, or draw another one first.",
			func() -> Rect2: return _screen.parts.enchant.get_global_rect(),
			func() -> bool: return false
		),
	]


func _insert_text() -> String:
	if _screen.stock.is_empty():
		return "You have no reagents yet, so put this away and buy one first."
	if _screen.search.is_hopeless():
		return "None of your reagents can make anything here, so put this away and get others."
	if _screen.board.reagents.is_empty() or _has_board_to_use():
		return "Click a reagent to insert it, which grows a binding to draw on."
	if _screen.board.can_insert():
		return "Nothing fits on this binding yet, so insert another reagent."
	return "Nothing fits on this binding, so take a reagent out and try another."


## A board on which something the player knows can be drawn
func _has_board_to_use() -> bool:
	return _first_that_fits() != null or _screen.board.can_enchant()


func _has_drawn() -> bool:
	return not _screen.board.threads.is_empty() or _screen.board.can_enchant()


func _first_that_fits() -> EnchantmentShape:
	for shape in _screen.board.known:
		if _screen.states.has(shape) and _screen.states[shape].fits():
			return shape
	return null


func _tray_rect() -> Rect2:
	return _screen.parts.tray.reagents_rect()


func _card_rect() -> Rect2:
	var shape := _first_that_fits()
	return _screen.parts.shelf.card_rect(shape) if shape != null else _tray_rect()


## The next thread to draw in the shape shown on the board
func _thread_rect() -> Rect2:
	var hint := _screen.parts.view.hint
	if hint == null:
		return _card_rect()
	var left := _screen.finder.missing(hint)
	if left.is_empty():
		return _shape_rect()
	return _round(Binding.thread_ends(left[0]))


func _shape_rect() -> Rect2:
	var hint := _screen.parts.view.hint
	return _round(hint.cells()) if hint != null else _card_rect()


func _round(cells: Array[Vector2i]) -> Rect2:
	var view := _screen.parts.view
	var out := Rect2(view.from_threads(Binding.to_point(cells[0])), Vector2.ZERO)
	for cell in cells:
		out = out.expand(view.from_threads(Binding.to_point(cell)))
	out = out.grow(ROUND_A_NODE * view.unit())
	out.position += view.global_position
	return out
