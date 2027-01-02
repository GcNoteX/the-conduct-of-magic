@tool
class_name EnchantmentPage
extends WorkshopPage

## Draws an enchantment, dresses it, and says whether it can be made

## Somebody wants to set who teaches it
signal story_asked

const REPORTS: Array[String] = ["Can it be made?", "Beside the others", "In the town"]
const VIEWS: Array[String] = ["Draw", "On a binding"]
const RIGHT_WIDTH := 836.0
const OLD_ANSWER := 0.45
const HINT := (
	"Drag to draw. Click a node to change it, a thread to take it away. "
	+ "Right click takes a node away."
)

var _board: ShapeBoard
var _growth: GrowthView
var _views: Array[Button] = []
var _draw_tools: Control
var _shape_tools: Control
var _growth_tools: Control
var _spot_label: Label
var _node_buttons: Array[NodeButton] = []
var _bare: Button
var _card: ShapePreview
var _name: LineEdit
var _summary: LineEdit
var _colour: ColorPickerButton
var _glow: ColorPickerButton
var _looks: LookPicker
var _problems: ProblemList
var _tabs: Array[Button] = []
var _making: MakingReport
var _comparing: CompareReport
var _town: TownReport
var _progress: HBoxContainer
var _bar: ProgressBar
var _stop: Button
## The order shown on the binding, and every place the enchantment fits on it
var _order: StudiedOrder
var _spots: Array[PlacedEnchantment] = []
var _spot := 0


func _make_draft() -> Resource:
	var out := EnchantmentShape.new()
	var all: Array[EnchantmentLook.Part] = []
	all.assign(EnchantmentLook.Part.values())
	LookBook.simple(_library.node_types)[0].dress(out, all)
	# A colour as far as can be from the ones in use
	var used: Array[float] = []
	for shape in _library.shapes():
		used.append(shape.colour.h)
	var best := 0.0
	var widest := -1.0
	for i in 24:
		var hue := i / 24.0
		var gap := 1.0
		for other in used:
			gap = minf(gap, minf(absf(hue - other), 1.0 - absf(hue - other)))
		if gap > widest:
			widest = gap
			best = hue
	out.colour = Color.from_hsv(best, 0.7, 0.95)
	out.glow = Color.from_hsv(best, 0.14, 1.0)
	return out


func _build() -> void:
	var middle := WorkshopStyle.add_column(self)
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build_board(middle)
	_problems = ProblemList.new()
	_problems.custom_minimum_size.y = WorkshopStyle.px(ProblemList.HEIGHT)
	middle.add_child(_problems)
	var right := WorkshopStyle.add_column(self, 14)
	right.custom_minimum_size.x = WorkshopStyle.px(RIGHT_WIDTH)
	_build_look(right)
	_build_reports(right)


func _build_board(middle: VBoxContainer) -> void:
	var top := WorkshopStyle.add_row(middle)
	_views = WorkshopStyle.add_choices(top, VIEWS, 0, _show_view)
	_views[1].tooltip_text = PlainWords.ABOUT_BINDING
	WorkshopStyle.add_space(top)
	_build_shape_tools(top)
	_board = ShapeBoard.new()
	_board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_board.type = _library.plain()
	_board.edit_started.connect(func(label: String) -> void: _library.history.begin(item, label))
	_board.edit_moved.connect(_library.history.touch)
	_board.edit_finished.connect(_library.history.commit)
	middle.add_child(_board)
	_growth = GrowthView.new()
	_growth.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.add_child(_growth)
	_build_draw_tools(middle)
	_build_growth_tools(middle)


func _build_draw_tools(middle: VBoxContainer) -> void:
	_draw_tools = WorkshopStyle.add_column(middle, 6)
	var row := WorkshopStyle.add_row(_draw_tools, 8)
	var group := ButtonGroup.new()
	for type: NodeType in _library.node_types + [WorkshopLibrary.ANY_NODE]:
		var button := NodeButton.new(type)
		button.button_group = group
		button.button_pressed = type == _board.type
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		button.tooltip_text = "New nodes are this, and nodes you click become this"
		button.pressed.connect(func() -> void: _board.type = type)
		row.add_child(button)
		_node_buttons.append(button)
	var hint := WorkshopStyle.add_small(_draw_tools, HINT)
	hint.autowrap_mode = TextServer.AUTOWRAP_OFF
	hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


func _build_shape_tools(top: HBoxContainer) -> void:
	_shape_tools = WorkshopStyle.add_row(top, 8)
	CandlelitStyles.add_button(_shape_tools, "Turn", _turn.bind(1, "Turn"))
	CandlelitStyles.add_button(_shape_tools, "Flip", _turn.bind(6, "Flip"))
	CandlelitStyles.add_button(_shape_tools, "Clear", _clear)
	var wake := CandlelitStyles.add_button(_shape_tools, "Wake", _wake)
	wake.tooltip_text = "See it wake up, as when the player finishes it"
	_bare = WorkshopStyle.add_switch(
		_shape_tools, "Bare", func(on: bool) -> void: _board.show_finished = not on
	)
	_bare.tooltip_text = "See the threads as they are before it wakes up"


func _build_growth_tools(middle: VBoxContainer) -> void:
	_growth_tools = WorkshopStyle.add_row(middle)
	CandlelitStyles.add_button(_growth_tools, "Previous place", _show_spot.bind(-1))
	CandlelitStyles.add_button(_growth_tools, "Next place", _show_spot.bind(1))
	_spot_label = WorkshopStyle.add_small(_growth_tools, "")
	_spot_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_spot_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _build_look(right: VBoxContainer) -> void:
	var card := WorkshopStyle.add_card(right)
	var row := WorkshopStyle.add_row(card, 16)
	_card = ShapePreview.new(EnchantmentShape.new())
	_card.custom_minimum_size = WorkshopStyle.size(170, 150)
	_card.tooltip_text = "As on its card in the game"
	row.add_child(_card)
	var fields := WorkshopStyle.add_column(row, 8)
	fields.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name = LineEdit.new()
	_name.placeholder_text = "Name"
	_name.add_theme_font_size_override("font_size", int(WorkshopStyle.px(26)))
	_name.text_changed.connect(_set_name)
	fields.add_child(_name)
	_summary = LineEdit.new()
	_summary.placeholder_text = "What it does to an item, in a few words"
	_summary.text_changed.connect(
		func(text: String) -> void: _change(&"summary", text, "Description", true)
	)
	fields.add_child(_summary)
	var colours := WorkshopStyle.add_row(fields, 12)
	_colour = _add_colour(colours, "Glow", &"colour")
	_glow = _add_colour(colours, "Bright middle", &"glow")
	_looks = LookPicker.new(_library)
	_looks.custom_minimum_size.y = WorkshopStyle.px(232)
	_looks.picked.connect(_wear)
	card.add_child(_looks)


func _add_colour(parent: Node, text: String, field: StringName) -> ColorPickerButton:
	var label := WorkshopStyle.add_small(parent, text)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var out := ColorPickerButton.new()
	out.custom_minimum_size = WorkshopStyle.size(110, 38)
	out.edit_alpha = false
	out.color_changed.connect(func(colour: Color) -> void: _change(field, colour, "Colour", true))
	parent.add_child(out)
	return out


func _build_reports(right: VBoxContainer) -> void:
	var card := WorkshopStyle.add_card(right, "", true)
	var head := WorkshopStyle.add_row(card, 6)
	_tabs = WorkshopStyle.add_choices(head, REPORTS, 0, _show_report)
	_progress = WorkshopStyle.add_row(card)
	_bar = ProgressBar.new()
	_bar.max_value = 1.0
	_bar.show_percentage = false
	_bar.custom_minimum_size.y = WorkshopStyle.px(10)
	_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_progress.add_child(_bar)
	_stop = CandlelitStyles.add_button(_progress, "Stop", _stop_or_start)
	_making = MakingReport.new(_library)
	_making.order_picked.connect(show_order)
	card.add_child(_making)
	_comparing = CompareReport.new(_library)
	_comparing.order_picked.connect(show_order)
	card.add_child(_comparing)
	_town = TownReport.new(_library)
	_town.worth_changed.connect(_set_worth)
	_town.story_asked.connect(story_asked.emit)
	card.add_child(_town)
	_show_report(0)


func _show_report(index: int) -> void:
	_making.visible = index == 0
	_comparing.visible = index == 1
	_town.visible = index == 2


func _show_view(index: int) -> void:
	_views[index].set_pressed_no_signal(true)
	_views[1 - index].set_pressed_no_signal(false)
	_board.visible = index == 0
	_draw_tools.visible = index == 0
	_shape_tools.visible = index == 0
	_growth.visible = index == 1
	_growth_tools.visible = index == 1
	if index == 1 and _order == null and item != null and _runner.study != null:
		var known := _runner.study.find_shape(item.draft)
		var orders := _runner.study.working(known) if known != null else []
		if orders.is_empty():
			_spot_label.text = "No order of reagents makes it yet."
		else:
			show_order(orders[0])


func _show_item(is_other: bool) -> void:
	if item == null:
		return
	var shape: EnchantmentShape = item.draft
	# Another page may have been looked at since, which searches without one enchantment in mind
	if is_other or is_visible_in_tree():
		_runner.focus_on(item)
	if is_other:
		_board.open(shape)
		_order = null
		_show_view(0)
	else:
		_board.follow(shape)
	_card.shape = shape
	_card.queue_redraw()
	_fill_field(_name, shape.display_name)
	_fill_field(_summary, shape.summary)
	_colour.color = shape.colour
	_glow.color = shape.glow
	_looks.refresh(item)
	_fill_reports()
	if _order != null and _growth.visible:
		show_order(_order, _spot)


func _is_mid_stroke() -> bool:
	if _board.is_drawing():
		_card.queue_redraw()
	return _board.is_drawing()


func _fill_reports() -> void:
	var shape: EnchantmentShape = item.draft
	_making.refresh(shape, _runner.study)
	_comparing.refresh(shape, _runner.study)
	_town.refresh(item, _runner.wishes, _runner.study)
	_problems.show_state(ContentProblems.of(item, _library, _runner.study), item, _runner, true)


func _on_studied() -> void:
	if item != null and not _board.is_drawing():
		_fill_reports()


func _on_study_moved() -> void:
	_bar.value = _runner.progress()
	_progress.visible = _runner.is_busy() or _runner.is_stopped
	_bar.visible = not _runner.is_stopped
	# What is shown is from before the last change
	var is_old := _runner.is_busy() or _runner.is_stopped
	_making.modulate.a = OLD_ANSWER if is_old else 1.0
	_comparing.modulate.a = _making.modulate.a
	_stop.text = "Look again" if _runner.is_stopped else "Stop"


func _stop_or_start() -> void:
	if _runner.is_stopped:
		_runner.want(0.0)
	else:
		_runner.stop()


func _wear(look: EnchantmentLook, parts: Array[EnchantmentLook.Part]) -> void:
	_library.history.edit(
		item, "Style", func(shape: EnchantmentShape) -> void: look.dress(shape, parts)
	)


func _set_worth(worth: int) -> void:
	_library.history.begin(item, "Worth", "worth")
	item.worth = worth
	_library.history.commit()


func _turn(by: int, label: String) -> void:
	if item.draft.cells.is_empty():
		return
	_library.history.edit(
		item, label, func(shape: EnchantmentShape) -> void: ShapeEditing.turn(shape, by)
	)
	_board.centre()


func _clear() -> void:
	_library.history.edit(item, "Clear", ShapeEditing.clear)
	_board.centre()


func _wake() -> void:
	_bare.button_pressed = false
	_board.wake()


## Shows an order on the board, as its reagents and essence are now
func show_order(order: StudiedOrder, spot: int = 0) -> void:
	_order = _as_it_is_now(order)
	_spots.clear()
	if not _growth.visible:
		_show_view(1)
	if _order == null:
		_growth.lay(null)
		_spot_label.text = "Something in that order is gone, or isn’t finished."
		return
	_spot = spot
	_growth.show_row(_order.essence, _order.reagents)
	var board := EnchantingBoard.new(_order.essence, [])
	board.binding = _growth.grown()
	_spots = board.placements(item.draft, true)
	_show_spot(0)


## Undo and reading files put new copies in place of the old ones, so an order is looked up again
func _as_it_is_now(order: StudiedOrder) -> StudiedOrder:
	var out := StudiedOrder.new()
	var essence := _library.find_id(WorkshopItem.Kind.ESSENCE, order.essence.id)
	if essence == null or not ContentProblems.can_apply(essence.draft):
		return null
	out.essence = essence.draft
	for reagent in order.reagents:
		var found := _library.find_id(WorkshopItem.Kind.REAGENT, reagent.id)
		if found == null or not ContentProblems.can_grow(found.draft):
			return null
		out.reagents.append(found.draft)
	return out


func _show_spot(by: int) -> void:
	if _order == null:
		return
	var where := "%s: %s" % [_order.essence.display_name, _order.describe()]
	if _spots.is_empty():
		var miss: NearMiss = null
		if not item.draft.cells.is_empty():
			miss = NearMiss.on(_growth.grown(), item.draft)
		_growth.lay_almost(miss)
		_spot_label.text = "%s. " % where
		_spot_label.text += "It doesn’t fit here." if miss == null else miss.describe()
		return
	_spot = posmod(_spot + by, _spots.size())
	_growth.lay(_spots[_spot])
	_spot_label.text = "Place %d of %d. %s" % [_spot + 1, _spots.size(), where]
