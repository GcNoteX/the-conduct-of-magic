class_name SideLayout
extends EnchantingLayout

## The binding on the left and everything else on the right

const MARGIN := 32


func arrange(root: Control, parts: EnchantingParts) -> void:
	parts.set_on_paper(false)
	parts.shelf.form = ShapeCard.Form.TILE
	parts.view.rounded = true
	parts.view.margins = Vector4.ZERO
	var edge := margin(root, MARGIN, MARGIN, MARGIN, MARGIN)
	edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var columns := row(edge, 36)
	var left := column(columns, 10)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.15
	parts.view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(parts.view)
	parts.message.custom_minimum_size.y = 44
	left.add_child(parts.message)
	left.add_child(parts.tools)
	var right := column(columns, 9)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var heading := row(right, 16)
	heading.add_child(parts.title)
	heading.add_child(parts.time)
	heading.add_child(parts.help)
	# With large text or many designs there is more than fits, and the way out stays in reach
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(scroll)
	var middle := column(scroll, 9)
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for part: Control in [parts.brief, parts.essence, parts.recipes, parts.tray, parts.shelf]:
		middle.add_child(part)
	parts.shelf.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(parts.outcome)
	right.add_child(parts.actions)
