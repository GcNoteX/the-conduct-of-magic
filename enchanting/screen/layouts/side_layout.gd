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
	# With larger text the right side is full, and the cards matter more than earlier designs
	var is_full := Settings.get_text_scale() > Settings.DEFAULT_TEXT_SCALE
	var right := column(columns, 9)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var heading := row(right, 16)
	heading.add_child(parts.title)
	heading.add_child(parts.time)
	heading.add_child(parts.help)
	var middle := scrolling_column(right, 9)
	for part: Control in [parts.brief, parts.tray, parts.shelf]:
		middle.add_child(part)
	if is_full:
		left.add_child(parts.essence)
		left.move_child(parts.essence, parts.view.get_index() + 1)
		left.add_child(parts.recipes)
	else:
		middle.add_child(parts.essence)
		middle.move_child(parts.essence, parts.tray.get_index())
		middle.add_child(parts.recipes)
		middle.move_child(parts.recipes, parts.tray.get_index())
	parts.shelf.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(parts.outcome)
	right.add_child(parts.actions)
