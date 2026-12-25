class_name PaletteLayout
extends Control

## Base for the layouts that hold the palette cards (sheet 0004): the collapsible sidebar and
## the quick palette. The table builds the cards and hands them over, and lays the layout over
## the board; a layout only decides where its cards sit.


## Replaces the cards shown, grouped into enchantments and materials
func set_cards(_enchantments: Array[PaletteCard], _materials: Array[PaletteCard]) -> void:
	pass


## How much of the board's left edge the layout can cover, in pixels, so the table can fit the
## board beside it rather than under it
func reserved_left() -> float:
	return 0.0


## Called when any card starts a drag, so a layout can get out of the way
func on_drag_started() -> void:
	pass


## Keyboard input the table passes on; returns true when the layout used it
func handle_key(_event: InputEventKey) -> bool:
	return false


func _clear(container: Node) -> void:
	for child in container.get_children():
		child.queue_free()
