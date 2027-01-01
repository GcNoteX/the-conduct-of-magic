@abstract class_name EnchantingLayout
extends RefCounted

## One way to lay out the enchanting screen. It only says where the parts go; the
## EnchantingScreen does everything else, so every layout works the same.

const NAMES: Array[String] = ["Side by side", "Edge to edge", "Open book"]


static func create(index: int) -> EnchantingLayout:
	match index:
		1:
			return WideLayout.new()
		2:
			return BookLayout.new()
	return SideLayout.new()


## Puts every part somewhere under `root`, which is empty and fills the screen
@abstract func arrange(root: Control, parts: EnchantingParts) -> void


## Whether the reagents and designs are one narrow column
func has_slim_tray() -> bool:
	return false


## A column that scrolls once it holds more than fits, such as with large text
static func scrolling_column(parent: Node, separation: int) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(scroll)
	var out := column(scroll, separation)
	out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	out.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return out


static func margin(parent: Node, left: int, top: int, right: int, bottom: int) -> MarginContainer:
	var out := MarginContainer.new()
	out.add_theme_constant_override("margin_left", left)
	out.add_theme_constant_override("margin_top", top)
	out.add_theme_constant_override("margin_right", right)
	out.add_theme_constant_override("margin_bottom", bottom)
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(out)
	return out


static func column(parent: Node, separation: int) -> VBoxContainer:
	var out := VBoxContainer.new()
	out.add_theme_constant_override("separation", separation)
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(out)
	return out


static func row(parent: Node, separation: int) -> HBoxContainer:
	var out := HBoxContainer.new()
	out.add_theme_constant_override("separation", separation)
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(out)
	return out
