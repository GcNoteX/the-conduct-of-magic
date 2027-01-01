class_name WideLayout
extends EnchantingLayout

## The binding fills the screen, with everything else in slim strips along its edges

const SIDE := 320
const TOP := 96
const BOTTOM := 104
const MARGIN := 20
const ACTIONS_WIDTH := 420


func arrange(root: Control, parts: EnchantingParts) -> void:
	parts.set_on_paper(false)
	parts.shelf.form = ShapeCard.Form.ROW
	parts.view.rounded = false
	root.add_child(parts.view)
	parts.view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var edge := margin(root, MARGIN, 12, MARGIN, 16)
	edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var rows := column(edge, 10)
	var top := row(rows, 20)
	parts.title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(parts.title)
	var words := column(top, 2)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_stretch_ratio = 3.0
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.add_child(parts.brief)
	words.add_child(parts.essence)
	top.add_child(parts.time)
	top.add_child(parts.help)
	var middle := row(rows, 0)
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var left_edge := column(middle, 0)
	left_edge.custom_minimum_size.x = SIDE
	var side := scrolling_column(left_edge, 10)
	side.add_child(parts.tray)
	side.add_child(parts.recipes)
	var gap := column(middle, 0)
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parts.shelf.custom_minimum_size.x = SIDE
	middle.add_child(parts.shelf)
	var keep_clear := func() -> void:
		var free := gap.get_global_rect()
		parts.view.margins = Vector4(
			free.position.x + MARGIN, TOP, root.size.x - free.end.x + MARGIN, BOTTOM
		)
	gap.item_rect_changed.connect(keep_clear)
	var bottom := row(rows, 24)
	bottom.size_flags_vertical = Control.SIZE_SHRINK_END
	var left := column(bottom, 6)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_child(parts.message)
	left.add_child(parts.tools)
	var right := column(bottom, 6)
	right.custom_minimum_size.x = ACTIONS_WIDTH
	right.alignment = BoxContainer.ALIGNMENT_END
	right.add_child(parts.outcome)
	right.add_child(parts.actions)


func has_slim_tray() -> bool:
	return true
