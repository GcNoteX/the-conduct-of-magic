class_name BoardTools
extends HFlowContainer

## The small buttons for the board: undo, redo, clearing, and how many triangles are lit. They
## never appear or vanish while the player works, so nothing moves under the mouse.

var _undo: Button
var _redo: Button
var _clear: Button
var _start_over: Button
var _wells: Button


func _init() -> void:
	add_theme_constant_override("h_separation", 10)


## Each button's action, in the order they stand
func build(
	undo: Callable, redo: Callable, clear: Callable, start_over: Callable, wells: Callable
) -> void:
	_undo = _add("Undo", undo, "Ctrl+Z")
	_redo = _add("Redo", redo, "Ctrl+Y")
	_clear = _add("Clear threads", clear, "Erases the threads that aren’t part of an enchantment")
	_start_over = _add("Start over", start_over, "Takes everything off. Undo brings it back.")
	_wells = _add("", wells, "")
	_wells.toggle_mode = true


func refresh(board: EnchantingBoard, history: BoardHistory, shows_wells: bool) -> void:
	_undo.disabled = not history.can_undo()
	_redo.disabled = not history.can_redo()
	_clear.disabled = board.threads.is_empty()
	_start_over.disabled = board.reagents.is_empty()
	var traits := board.essence.traits
	_wells.visible = not traits.is_empty()
	_wells.set_pressed_no_signal(shows_wells)
	if not traits.is_empty():
		_wells.tooltip_text = "Click to see every triangle.\n" + TraitWords.explain(traits[0])
		var element := traits[0].element
		_wells.text = (
			"Lit %s triangles: %d of %d"
			% [element.display_name.to_lower(), board.lit_wells(element), traits[0].wells_needed]
		)


func _add(text: String, action: Callable, tip: String) -> Button:
	var out := CandlelitStyles.add_button(self, text, action)
	out.tooltip_text = tip
	out.custom_minimum_size.y = 44
	return out
