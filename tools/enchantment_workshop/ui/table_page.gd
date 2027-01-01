@tool
class_name TablePage
extends HBoxContainer

## Every enchantment against every essence and reagent, and the gaps that shows: what nobody can
## make, what is never needed, and what solves everything

## Open this enchantment, and show this order on its board if there is one
signal enchantment_asked(shape: EnchantmentShape, order: StudiedOrder)

const SIDE_WIDTH := 640.0
const MOST_LISTED := 10
const CELL := Vector2(132, 84)

var _library: WorkshopLibrary
var _runner: StudyRunner
var _grid: GridContainer
var _findings: VBoxContainer
var _picked: VBoxContainer


func _init(library: WorkshopLibrary, runner: StudyRunner) -> void:
	_library = library
	_runner = runner


func _ready() -> void:
	add_theme_constant_override("separation", int(WorkshopStyle.px(18)))
	var card := WorkshopStyle.add_card(self)
	var frame := card.get_parent() as Control
	frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_child(scroll)
	_grid = GridContainer.new()
	_grid.add_theme_constant_override("h_separation", int(WorkshopStyle.px(6)))
	_grid.add_theme_constant_override("v_separation", int(WorkshopStyle.px(6)))
	scroll.add_child(_grid)
	WorkshopStyle.add_small(
		card,
		(
			"Under an essence: how many orders of reagents work, and the cheapest. Under a reagent:"
			+ " whether the enchantment needs it. Click a number to see its orders."
		)
	)
	var side := WorkshopStyle.add_column(self, 14)
	side.custom_minimum_size.x = WorkshopStyle.px(SIDE_WIDTH)
	_findings = WorkshopStyle.add_scroll(WorkshopStyle.add_card(side, "What stands out", true), 6)
	_picked = WorkshopStyle.add_scroll(WorkshopStyle.add_card(side, "Orders", true), 6)
	_runner.finished.connect(refresh)
	visibility_changed.connect(refresh)
	_list_orders("Orders that can make any enchantment, one at a time", [])


func refresh() -> void:
	if not is_visible_in_tree() or _runner.study == null:
		return
	var study := _runner.study
	_build_grid(study)
	_build_findings(study)
	_list_orders("These orders can make any enchantment, one at a time:", study.all_in_one())


func _build_grid(study: ContentStudy) -> void:
	CandlelitStyles.clear(_grid)
	_grid.columns = 1 + study.essences.size() + study.reagents.size()
	_grid.add_child(Control.new())
	for essence in study.essences:
		WorkshopStyle.explain(_add_header(essence.display_name, null), PlainWords.ABOUT_ESSENCE)
	for reagent in study.reagents:
		_add_header(reagent.display_name, reagent.icon)
	for shape in study.shapes:
		_add_name(shape)
		for essence in study.essences:
			_add_count(shape, essence, study)
		for reagent in study.reagents:
			_add_use(shape, reagent, study)


func _add_header(text: String, picture: Texture2D) -> Label:
	var column := WorkshopStyle.add_column(_grid, 2)
	column.alignment = BoxContainer.ALIGNMENT_END
	column.custom_minimum_size.x = WorkshopStyle.px(CELL.x)
	if picture != null:
		CandlelitStyles.add_picture(column, picture, WorkshopStyle.size(42, 42))
	var label := CandlelitStyles.add_label(column, text)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", CandlelitStyles.GOLD)
	return label


func _add_name(shape: EnchantmentShape) -> void:
	var button := CandlelitStyles.add_button(
		_grid, "", enchantment_asked.emit.bind(shape, null), WorkshopStyle.QUIET_BUTTON
	)
	button.custom_minimum_size = WorkshopStyle.size(250, CELL.y)
	button.tooltip_text = "Open it"
	var picture := ShapePreview.new(shape)
	picture.custom_minimum_size = WorkshopStyle.size(84, CELL.y - 14)
	WorkshopStyle.fill_button(button, picture, shape.display_name)


func _add_count(shape: EnchantmentShape, essence: EssenceDefinition, study: ContentStudy) -> void:
	var orders := study.working(shape, essence)
	var share := float(orders.size()) / maxi(1, study.on(essence).size())
	var cheapest := ContentStudy.cheapest(orders)
	var text := "never"
	if not orders.is_empty():
		text = (
			"%d\n%s"
			% [orders.size(), "not for sale" if cheapest == null else "%d gold" % cheapest.cost]
		)
	var title := "%s on %s" % [shape.display_name, essence.display_name.to_lower()]
	var button := CandlelitStyles.add_button(_grid, text, _list_orders.bind(title, orders, shape))
	var colour := Color("4b1f2a")
	if not orders.is_empty():
		colour = Color("20143a").lerp(Color("2f6b4a"), clampf(0.25 + share, 0.0, 1.0))
	_paint(button, colour)
	button.tooltip_text = "%d of %d orders" % [orders.size(), study.on(essence).size()]


func _add_use(shape: EnchantmentShape, reagent: ReagentDefinition, study: ContentStudy) -> void:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = WorkshopStyle.size(CELL.x, CELL.y)
	_grid.add_child(panel)
	var text := "–"
	var colour := Color("150d22")
	var ink := Color(WorkshopStyle.QUIET, 0.5)
	if study.is_needed(reagent, shape):
		text = "needed"
		colour = Color("5a3d16")
		ink = CandlelitStyles.BRIGHT_GOLD
	elif study.is_useful(reagent, shape):
		text = "helps"
		colour = Color("2b1d42")
		ink = CandlelitStyles.CREAM
	panel.add_theme_stylebox_override("panel", WorkshopStyle.cell_box(colour))
	var label := WorkshopStyle.add_small(panel, text, ink)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _paint(button: Button, colour: Color) -> void:
	button.custom_minimum_size = WorkshopStyle.size(CELL.x, CELL.y)
	button.add_theme_stylebox_override("normal", WorkshopStyle.cell_box(colour))
	button.add_theme_stylebox_override("hover", WorkshopStyle.cell_box(colour.lightened(0.15)))


func _build_findings(study: ContentStudy) -> void:
	CandlelitStyles.clear(_findings)
	for shape in study.shapes:
		_find_in_shape(shape, study)
	for reagent in study.reagents:
		var used := study.shapes.filter(
			func(s: EnchantmentShape) -> bool: return study.is_useful(reagent, s)
		)
		if used.is_empty():
			_add_finding("%s is never needed." % reagent.display_name, CandlelitStyles.GOLD)
		elif used.size() == 1 and study.shapes.size() > 1:
			_add_finding("%s only helps with %s." % [reagent.display_name, used[0].display_name])
	for essence in study.essences:
		_find_in_essence(essence, study)


func _find_in_shape(shape: EnchantmentShape, study: ContentStudy) -> void:
	var places: PackedStringArray = []
	for essence in study.essences:
		var orders := study.working(shape, essence)
		if not orders.is_empty():
			places.append(essence.display_name.to_lower())
		if orders.size() == 1:
			var text := "%s on %s has one answer only: %s."
			_add_finding(
				text % [shape.display_name, essence.display_name.to_lower(), orders[0].describe()]
			)
	if places.is_empty():
		_add_finding("Nobody can make %s." % shape.display_name, WorkshopStyle.BAD)
	elif places.size() < study.essences.size():
		_add_finding("%s can only be made on %s." % [shape.display_name, PlainWords.list(places)])


## The one order that makes the most, which the player may never have to change
func _find_in_essence(essence: EssenceDefinition, study: ContentStudy) -> void:
	var best: StudiedOrder = null
	for order in study.on(essence):
		if best == null or order.ways.size() > best.ways.size():
			best = order
	if best == null or best.ways.size() < 2:
		return
	var makes_all := best.ways.size() == study.shapes.size()
	var many := (
		"every enchantment"
		if makes_all
		else "%d of %d enchantments" % [best.ways.size(), study.shapes.size()]
	)
	_add_finding(
		"On %s, one order makes %s: %s." % [essence.display_name.to_lower(), many, best.describe()],
		CandlelitStyles.GOLD if makes_all else CandlelitStyles.CREAM
	)


func _add_finding(text: String, colour: Color = CandlelitStyles.CREAM) -> void:
	WorkshopStyle.add_small(_findings, text, colour)


func _list_orders(title: String, orders: Array, shape: EnchantmentShape = null) -> void:
	CandlelitStyles.clear(_picked)
	CandlelitStyles.add_text(_picked, title)
	if orders.is_empty():
		WorkshopStyle.add_small(_picked, "None.")
	for order: StudiedOrder in orders.slice(0, MOST_LISTED):
		var row := WorkshopStyle.add_row(_picked, 12)
		WorkshopStyle.add_reagents(row, order.reagents, 32)
		var price := ", %d gold" % order.cost if order.cost >= 0 else ""
		var words := WorkshopStyle.add_small(
			row, "%s: %s%s" % [order.essence.display_name, order.describe(), price]
		)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if shape != null:
			CandlelitStyles.add_button(
				row, "Show", enchantment_asked.emit.bind(shape, order), WorkshopStyle.QUIET_BUTTON
			)
	if orders.size() > MOST_LISTED:
		WorkshopStyle.add_small(_picked, "And %d more." % (orders.size() - MOST_LISTED))
