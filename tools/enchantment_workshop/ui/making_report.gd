@tool
class_name MakingReport
extends VBoxContainer

## Whether an enchantment can be made: for each essence, which orders of reagents allow it, the
## shortest and the cheapest, and in how many places each leaves room for it

## Show this order on the board
signal order_picked(order: StudiedOrder)

const FEW := 12

var _library: WorkshopLibrary
var _rows: VBoxContainer
## The essences whose every order is listed
var _opened: Array[StringName] = []
var _last_shape: EnchantmentShape
var _last_study: ContentStudy


func _init(library: WorkshopLibrary) -> void:
	_library = library


func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rows = WorkshopStyle.add_scroll(self, 12)


func refresh(shape: EnchantmentShape, study: ContentStudy) -> void:
	_last_shape = shape
	_last_study = study
	CandlelitStyles.clear(_rows)
	if shape.links.is_empty():
		WorkshopStyle.add_small(_rows, "Draw something first.")
		return
	var known := study.find_shape(shape) if study != null else null
	if known == null:
		WorkshopStyle.add_small(_rows, "Not checked yet.")
		return
	_add_verdict(known, study)
	for essence in study.essences:
		_add_essence(known, essence, study)


func _add_verdict(shape: EnchantmentShape, study: ContentStudy) -> void:
	var can: PackedStringArray = []
	var cannot: PackedStringArray = []
	for essence in study.essences:
		var works := not study.working(shape, essence).is_empty()
		(can if works else cannot).append(essence.display_name.to_lower())
	var text := "Yes, on %s." % PlainWords.list(can)
	if can.is_empty():
		text = "No. Nothing grows the nodes it needs."
	elif not cannot.is_empty():
		text += " Not on %s." % PlainWords.list(cannot)
	var label := CandlelitStyles.add_text(_rows, text)
	label.add_theme_color_override(
		"font_color", WorkshopStyle.BAD if can.is_empty() else WorkshopStyle.GOOD
	)


func _add_essence(shape: EnchantmentShape, essence: EssenceDefinition, study: ContentStudy) -> void:
	var orders := study.working(shape, essence)
	var all := study.on(essence).size()
	var block := WorkshopStyle.add_column(_rows, 6)
	var head := WorkshopStyle.add_row(block, 14)
	var name := CandlelitStyles.add_label(head, essence.display_name)
	name.add_theme_color_override("font_color", CandlelitStyles.GOLD)
	_add_plain(head, "%d of %d reagent orders work" % [orders.size(), all])
	if orders.is_empty():
		return
	WorkshopStyle.add_space(head)
	var cheapest := ContentStudy.cheapest(orders)
	if cheapest == orders[0]:
		_add_plain(head, "Shortest and cheapest, %d gold" % cheapest.cost)
		_add_order(head, cheapest, "")
		_add_all(block, shape, essence, orders)
		return
	_add_plain(head, "Shortest")
	_add_order(head, orders[0], "")
	if cheapest == null:
		_add_plain(head, "Not for sale")
	else:
		_add_plain(head, "Cheapest, %d gold" % cheapest.cost)
		_add_order(head, cheapest, "")
	_add_all(block, shape, essence, orders)


func _add_all(
	block: VBoxContainer,
	shape: EnchantmentShape,
	essence: EssenceDefinition,
	orders: Array[StudiedOrder]
) -> void:
	var flow := WorkshopStyle.add_flow(block, 6)
	var is_open := essence.id in _opened
	for order in orders.slice(0, orders.size() if is_open else FEW):
		_add_order(flow, order, "×%d" % order.ways[shape])
	if orders.size() > FEW:
		var more := "Show fewer" if is_open else "%d more" % (orders.size() - FEW)
		CandlelitStyles.add_button(flow, more, _toggle.bind(essence.id), WorkshopStyle.QUIET_BUTTON)


func _add_order(parent: Node, order: StudiedOrder, words: String) -> void:
	var button := CandlelitStyles.add_button(
		parent, "", order_picked.emit.bind(order), WorkshopStyle.PICK_BUTTON
	)
	var price := "%d gold" % order.cost if order.cost >= 0 else "not all for sale"
	var ways := PlainWords.count(order.ways.get(_last_study.find_shape(_last_shape), 0), "place")
	button.tooltip_text = (
		"%s on %s\n%s, %s to draw it\nClick to see it on the board"
		% [order.describe(), order.essence.display_name.to_lower(), price, ways]
	)
	var row := WorkshopStyle.add_reagents(button, order.reagents, 28)
	row.position = Vector2(WorkshopStyle.px(7), WorkshopStyle.px(5))
	if not words.is_empty():
		_add_plain(row, words)
	# A button doesn't grow with what is put in it
	row.resized.connect(func() -> void: button.custom_minimum_size = _room_for(row))
	button.custom_minimum_size = _room_for(row)


func _room_for(row: Control) -> Vector2:
	return row.get_combined_minimum_size() + WorkshopStyle.size(14, 10)


func _toggle(id: StringName) -> void:
	if id in _opened:
		_opened.erase(id)
	else:
		_opened.append(id)
	refresh(_last_shape, _last_study)


func _add_plain(parent: Node, text: String) -> Label:
	var out := WorkshopStyle.add_small(parent, text)
	out.autowrap_mode = TextServer.AUTOWRAP_OFF
	out.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return out
