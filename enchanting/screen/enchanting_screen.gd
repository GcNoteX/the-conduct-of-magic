class_name EnchantingScreen
extends Control

## Where the player enchants one item: insert reagents on the right, draw on the binding on the
## left, then press Enchant. Designs made before can be repeated with one click.

## Enchanted. The design says which reagents were used and what the item now has.
signal enchanted(design: EnchantingDesign)
## Put away without enchanting. The board keeps what was drawn.
signal put_away

var board: EnchantingBoard
## How many of each reagent the player has, including any inserted now
var stock: Dictionary[ReagentDefinition, int] = {}

var _designs: Array[EnchantingDesign] = []
var _view: BindingView
var _pen: BindingPen
var _message: Label
var _title: Label
var _time: Label
var _brief: Label
var _essence_text: Label
var _reagent_grid: GridContainer
var _slots: HBoxContainer
var _wells_button: Button
var _clear_button: Button
var _shape_grid: GridContainer
var _design_box: VBoxContainer
var _enchant_button: Button
var _outcome: Label
var _refresh_queued := false
var _sounds := EnchantingSounds.new()


func _ready() -> void:
	theme = CandlelitStyles.THEME
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	add_child(_sounds)
	enchanted.connect(_sounds.play_enchanted.unbind(1))


## Starts on an item, or goes back to it: `new_board` may already have things drawn on it.
## `brief` says what somebody asked for, if anyone did.
func open(
	title: String,
	brief: String,
	new_board: EnchantingBoard,
	new_stock: Dictionary[ReagentDefinition, int],
	designs: Array[EnchantingDesign]
) -> void:
	if board != null:
		board.changed.disconnect(_queue_refresh)
		board.announced.disconnect(_say)
	board = new_board
	stock = new_stock
	_designs = designs.filter(func(d: EnchantingDesign) -> bool: return d.essence == board.essence)
	board.changed.connect(_queue_refresh)
	board.announced.connect(_say)
	_sounds.watch(board)
	_title.text = title
	_brief.text = brief
	_brief.visible = not brief.is_empty()
	_essence_text.text = board.essence.summary
	_view.show_wells = false
	_view.show_board(board)
	_build_shapes()
	_say("" if board.reagents.is_empty() else "Drag from node to node to draw.")
	_refresh()


## For games where time passes meanwhile. Nothing is shown until this is called.
func show_time(text: String) -> void:
	_time.text = text


func _queue_refresh() -> void:
	if not _refresh_queued:
		_refresh_queued = true
		_refresh.call_deferred()


func _say(text: String) -> void:
	_message.text = text


func _refresh() -> void:
	_refresh_queued = false
	_build_reagents()
	_build_designs()
	var trait_rules := board.essence.traits
	_wells_button.visible = not trait_rules.is_empty() and not board.reagents.is_empty()
	if not trait_rules.is_empty():
		var lit := board.lit_wells(trait_rules[0].element)
		_wells_button.text = (
			"Lit %s triangles: %d of %d"
			% [trait_rules[0].element.display_name.to_lower(), lit, trait_rules[0].wells_needed]
		)
	_clear_button.visible = not board.threads.is_empty()
	_enchant_button.disabled = not board.can_enchant()
	_outcome.text = _outcome_text()


func _outcome_text() -> String:
	if not board.can_enchant():
		return "Finish at least one enchantment first."
	var names: PackedStringArray = []
	for p in board.placed:
		names.append(p.shape.display_name)
	var out := "It will have %s" % ", ".join(names)
	for t in board.traits():
		out += " and come out %s" % t.display_name
	return out + "."


func _enchant() -> void:
	enchanted.emit(board.to_design())


func _repeat(design: EnchantingDesign) -> void:
	enchanted.emit(design)


func _can_afford(design: EnchantingDesign) -> bool:
	var cost := design.cost()
	return cost.keys().all(func(r: ReagentDefinition) -> bool: return stock.get(r, 0) >= cost[r])


func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color("120b1c")
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 32)
	add_child(margin)
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 36)
	margin.add_child(columns)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.15
	columns.add_child(left)
	_view = BindingView.new()
	_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(_view)
	_pen = BindingPen.new(_view)
	add_child(_pen)
	var under := HBoxContainer.new()
	under.custom_minimum_size.y = 48
	left.add_child(under)
	_message = CandlelitStyles.add_label(under, "")
	_message.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_wells_button = CandlelitStyles.add_button(
		under, "", func() -> void: _view.show_wells = not _view.show_wells
	)
	_clear_button = CandlelitStyles.add_button(
		under, "Clear plain threads", func() -> void: board.clear_threads()
	)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 9)
	columns.add_child(right)
	var heading := HBoxContainer.new()
	right.add_child(heading)
	_title = CandlelitStyles.add_text(heading, "", CandlelitStyles.TITLE_LABEL)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_time = CandlelitStyles.add_label(heading, "", CandlelitStyles.TITLE_LABEL)
	_brief = CandlelitStyles.add_label(right, "")
	_brief.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_essence_text = CandlelitStyles.add_label(right, "", CandlelitStyles.SOFT_LABEL)
	_essence_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_design_box = VBoxContainer.new()
	right.add_child(_design_box)
	CandlelitStyles.add_label(right, "Insert reagents", CandlelitStyles.HEADING_LABEL)
	_reagent_grid = GridContainer.new()
	_reagent_grid.columns = 2
	right.add_child(_reagent_grid)
	_slots = HBoxContainer.new()
	right.add_child(_slots)
	CandlelitStyles.add_label(right, "Draw these on the binding", CandlelitStyles.HEADING_LABEL)
	_shape_grid = GridContainer.new()
	_shape_grid.columns = 4
	_shape_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(_shape_grid)
	_outcome = CandlelitStyles.add_label(right, "", CandlelitStyles.SOFT_LABEL)
	_outcome.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var actions := HBoxContainer.new()
	right.add_child(actions)
	_enchant_button = CandlelitStyles.add_button(
		actions, "Enchant", _enchant, CandlelitStyles.GOLD_BUTTON
	)
	_enchant_button.custom_minimum_size = Vector2(0, 60)
	_enchant_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_enchant_button.size_flags_stretch_ratio = 2.0
	var away := CandlelitStyles.add_button(
		actions, "Put it away", put_away.emit, CandlelitStyles.LEAVE_BUTTON
	)
	away.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _build_reagents() -> void:
	CandlelitStyles.clear(_reagent_grid)
	CandlelitStyles.clear(_slots)
	var inserted := EnchantingDesign.count(board.reagents)
	for reagent in stock:
		var left: int = stock[reagent] - inserted.get(reagent, 0)
		var button := CandlelitStyles.add_button(
			_reagent_grid,
			"%s, %d left\n%s" % [reagent.display_name, left, reagent.summary],
			func() -> void: board.insert(reagent)
		)
		button.icon = reagent.icon
		button.expand_icon = true
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.add_theme_constant_override("icon_max_width", 56)
		button.add_theme_font_size_override("font_size", 19)
		button.custom_minimum_size = Vector2(0, 72)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.disabled = left < 1 or not board.can_insert()
	if stock.is_empty():
		CandlelitStyles.add_label(
			_reagent_grid, "You have no reagents.", CandlelitStyles.SOFT_LABEL
		)
	for i in board.essence.max_reagents:
		var filled := i < board.reagents.size()
		var text := "Empty"
		if filled:
			text = "Take out %s" % board.reagents[i].display_name.to_lower()
		var slot := CandlelitStyles.add_button(_slots, text, func() -> void: board.take_out(i))
		slot.add_theme_font_size_override("font_size", 19)
		slot.custom_minimum_size = Vector2(0, 44)
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.disabled = not filled


func _build_shapes() -> void:
	CandlelitStyles.clear(_shape_grid)
	for shape in board.known:
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_shape_grid.add_child(card)
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 4)
		card.add_child(box)
		var preview := ShapePreview.new(shape)
		preview.custom_minimum_size = Vector2(120, 116)
		box.add_child(preview)
		var title := CandlelitStyles.add_label(box, shape.display_name)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		title.add_theme_font_size_override("font_size", 20)
		var turns := HBoxContainer.new()
		box.add_child(turns)
		var turn := CandlelitStyles.add_button(
			turns,
			"Turn",
			func() -> void:
				var flipped := preview.turn >= 6
				preview.turn = (preview.turn + 1) % 6 + (6 if flipped else 0)
		)
		turn.add_theme_font_size_override("font_size", 18)
		turn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var flip := CandlelitStyles.add_button(
			turns,
			"Flip",
			func() -> void: preview.turn = (preview.turn + 6) % EnchantmentShape.TURNS
		)
		flip.add_theme_font_size_override("font_size", 18)
		flip.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _build_designs() -> void:
	CandlelitStyles.clear(_design_box)
	_design_box.visible = not _designs.is_empty()
	if _designs.is_empty():
		return
	CandlelitStyles.add_label(_design_box, "Repeat a design", CandlelitStyles.HEADING_LABEL)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 76
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_design_box.add_child(scroll)
	var row := HBoxContainer.new()
	scroll.add_child(row)
	for design in _designs:
		var names: PackedStringArray = []
		for shape in design.shapes():
			names.append(shape.display_name)
		for t in design.traits:
			names.append(t.display_name)
		var cost: PackedStringArray = []
		for reagent in design.reagents:
			cost.append(reagent.display_name.to_lower())
		var button := CandlelitStyles.add_button(
			row, "%s\nUses %s" % [", ".join(names), ", ".join(cost)], _repeat.bind(design)
		)
		button.add_theme_font_size_override("font_size", 18)
		button.disabled = not _can_afford(design)
