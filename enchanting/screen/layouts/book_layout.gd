class_name BookLayout
extends EnchantingLayout

## An open book: the binding on one page, and one enchantment at a time on the other

const MARGIN := 28
const PAGE_WIDTH := 820
const PAGE_MARGIN := 18


func arrange(root: Control, parts: EnchantingParts) -> void:
	parts.set_on_paper(true)
	parts.shelf.form = ShapeCard.Form.PAGE
	parts.view.rounded = true
	parts.view.margins = Vector4.ZERO
	var edge := margin(root, MARGIN, MARGIN, MARGIN, MARGIN)
	edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var pages := row(edge, 0)
	var left := _add_page(pages)
	left.get_parent().get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var heading := row(left, 16)
	heading.add_child(parts.title)
	heading.add_child(parts.time)
	heading.add_child(parts.help)
	left.add_child(parts.brief)
	left.add_child(parts.essence)
	parts.view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(parts.view)
	var strip := PanelContainer.new()
	left.add_child(strip)
	var under := column(strip, 8)
	under.add_child(parts.message)
	under.add_child(parts.tools)
	var right := _add_page(pages)
	right.get_parent().get_parent().custom_minimum_size.x = PAGE_WIDTH
	right.add_child(parts.shelf)
	right.add_child(parts.recipes)
	right.add_child(parts.tray)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(gap)
	right.add_child(parts.outcome)
	right.add_child(parts.actions)


## A parchment page, and the column on it
func _add_page(parent: Node) -> VBoxContainer:
	var page := PanelContainer.new()
	page.theme_type_variation = CandlelitStyles.PARCHMENT_PANEL
	parent.add_child(page)
	return column(margin(page, PAGE_MARGIN, PAGE_MARGIN, PAGE_MARGIN, PAGE_MARGIN), 10)
