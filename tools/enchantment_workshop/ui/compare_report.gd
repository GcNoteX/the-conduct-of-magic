@tool
class_name CompareReport
extends VBoxContainer

## How an enchantment stands next to the others: how hard it is, whether one is part of another,
## and whether both fit on one item

signal order_picked(order: StudiedOrder)

const BAR_HEIGHT := 14.0

var _library: WorkshopLibrary
var _rows: VBoxContainer


func _init(library: WorkshopLibrary) -> void:
	_library = library


func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rows = WorkshopStyle.add_scroll(self, 12)


func refresh(shape: EnchantmentShape, study: ContentStudy) -> void:
	CandlelitStyles.clear(_rows)
	var known := study.find_shape(shape) if study != null else null
	if shape.links.is_empty() or known == null:
		WorkshopStyle.add_small(
			_rows, "Draw something first." if shape.links.is_empty() else "Not checked yet."
		)
		return
	_add_hardness(known, study)
	for other in study.shapes:
		if other != known:
			_add_other(known, other, study)


func _add_hardness(shape: EnchantmentShape, study: ContentStudy) -> void:
	var block := WorkshopStyle.add_column(_rows, 6)
	var title := CandlelitStyles.add_label(block, "How hard it is to make")
	title.add_theme_color_override("font_color", CandlelitStyles.GOLD)
	WorkshopStyle.explain(title, PlainWords.ABOUT_DIFFICULTY)
	WorkshopStyle.add_small(
		block, "Few working orders, many reagents and many threads make it harder."
	)
	var order := study.shapes.duplicate()
	order.sort_custom(
		func(a: EnchantmentShape, b: EnchantmentShape) -> bool:
			return _score(a, study) < _score(b, study)
	)
	var grid := GridContainer.new()
	grid.columns = 3
	block.add_child(grid)
	for other: EnchantmentShape in order:
		var is_this := other == shape
		var colour := CandlelitStyles.BRIGHT_GOLD if is_this else WorkshopStyle.QUIET
		var score := study.hardness(other)
		_plain(grid, _name_of(other), colour)
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size = WorkshopStyle.size(100, BAR_HEIGHT)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.value = maxf(score, 0.0)
		bar.modulate.a = 1.0 if is_this else 0.55
		grid.add_child(bar)
		var words := PlainWords.difficulty(score)
		if score >= 0.0:
			words = "%d, %s" % [roundi(score), words]
		_plain(grid, words, colour)


func _score(shape: EnchantmentShape, study: ContentStudy) -> float:
	var out := study.hardness(shape)
	return out if out >= 0.0 else 1000.0


func _add_other(shape: EnchantmentShape, other: EnchantmentShape, study: ContentStudy) -> void:
	var row := WorkshopStyle.add_row(_rows, 14)
	var picture := ShapePreview.new(other)
	picture.custom_minimum_size = WorkshopStyle.size(84, 78)
	picture.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(picture)
	var words := WorkshopStyle.add_column(row, 3)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	CandlelitStyles.add_label(words, _name_of(other))
	var relation := _relation(shape, other)
	if not relation.is_empty():
		WorkshopStyle.add_small(words, relation, CandlelitStyles.GOLD)
	var line := WorkshopStyle.add_flow(words, 0)
	_plain(line, "Both on one item:", WorkshopStyle.QUIET)
	if study.focus != shape:
		_plain(line, "   still checking…", WorkshopStyle.QUIET)
		return
	for essence in study.essences:
		var orders := study.together(other, essence)
		if orders.is_empty():
			_plain(line, "   never on %s   " % essence.display_name.to_lower(), WorkshopStyle.BAD)
			continue
		var text := "%s, %s" % [essence.display_name, PlainWords.count(orders.size(), "order")]
		var button := CandlelitStyles.add_button(
			line, text, order_picked.emit.bind(orders[0]), WorkshopStyle.QUIET_BUTTON
		)
		button.add_theme_color_override("font_color", WorkshopStyle.GOOD)
		button.add_theme_font_size_override("font_size", int(WorkshopStyle.px(18)))
		button.tooltip_text = ("Shortest: %s\nClick to see it on the board" % orders[0].describe())


func _relation(shape: EnchantmentShape, other: EnchantmentShape) -> String:
	if ShapeCompare.same(shape, other):
		return "The same shape, turned or flipped. Only one of them can wake up."
	if ShapeCompare.contains(shape, other):
		return "Part of this one. Finishing this takes it in."
	if ShapeCompare.contains(other, shape):
		return "This one is part of it, and gets taken in when it is finished."
	if ShapeCompare.same(shape, other, false):
		return "The same outline with other nodes."
	return ""


func _name_of(shape: EnchantmentShape) -> String:
	return shape.display_name if not shape.display_name.strip_edges().is_empty() else "This one"


func _plain(parent: Node, text: String, colour: Color) -> Label:
	var out := WorkshopStyle.add_small(parent, text, colour)
	out.autowrap_mode = TextServer.AUTOWRAP_OFF
	out.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return out
