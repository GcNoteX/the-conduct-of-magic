class_name RecipeShelf
extends VBoxContainer

## Designs the player has made before on this kind of item. Each can be made again at once, or
## drawn on the board again to look at and change.

signal repeat_wanted(design: EnchantingDesign)
signal draw_wanted(design: EnchantingDesign)

const TITLE := "Repeat a design"
const ICON := 28.0
## About two lines of designs; more than that scroll
const MOST_HEIGHT := 150.0

var heading_style := CandlelitStyles.HEADING_LABEL

var _designs: Array[EnchantingDesign] = []
## A narrow column instead of lines across
var _slim := false
var _loss_of: Callable
var _stock: Dictionary[ReagentDefinition, int] = {}


## Designs the player can pay for come first. The list hides itself when there are none.
## `loss_of` says which reagents already in the item a design would lose, or "".
func open(
	designs: Array[EnchantingDesign],
	stock: Dictionary[ReagentDefinition, int],
	slim: bool,
	loss_of: Callable
) -> void:
	_loss_of = loss_of
	_slim = slim
	_stock = stock
	_designs = designs.filter(can_pay)
	_designs.append_array(designs.filter(func(d: EnchantingDesign) -> bool: return not can_pay(d)))
	visible = not _designs.is_empty()
	_build()


func can_pay(design: EnchantingDesign) -> bool:
	return missing_text(design).is_empty()


## What the player would have to get first, such as "1 more ruby". "" if nothing.
func missing_text(design: EnchantingDesign) -> String:
	var out: PackedStringArray = []
	var cost := design.cost()
	for reagent in cost:
		var short: int = cost[reagent] - _stock.get(reagent, 0)
		if short > 0:
			out.append("%d more %s" % [short, reagent.display_name.to_lower()])
	return " and ".join(out)


func _build() -> void:
	CandlelitStyles.clear(self)
	CandlelitStyles.add_label(self, TITLE, heading_style)
	var list: Node = self
	# A narrow column is the layout's to scroll, together with the reagents above it
	if not _slim:
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		add_child(scroll)
		var lines := HFlowContainer.new()
		lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(lines)
		lines.minimum_size_changed.connect(
			func() -> void:
				scroll.custom_minimum_size.y = minf(lines.get_minimum_size().y, MOST_HEIGHT)
		)
		list = lines
	for design in _designs:
		_add_recipe(list, design)


func _add_recipe(parent: Node, design: EnchantingDesign) -> void:
	var card := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = CandlelitStyles.DUSK
	style.set_corner_radius_all(10)
	style.set_content_margin_all(6.0)
	style.content_margin_left = 12.0
	card.add_theme_stylebox_override("panel", style)
	parent.add_child(card)
	var box: BoxContainer = VBoxContainer.new() if _slim else HBoxContainer.new()
	box.add_theme_constant_override("separation", 6 if _slim else 10)
	card.add_child(box)
	var names: PackedStringArray = []
	for shape in design.shapes():
		names.append(shape.display_name)
	for t in design.traits:
		names.append(t.display_name)
	var title := CandlelitStyles.add_label(box, ", ".join(names))
	if _slim:
		title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var icons := HBoxContainer.new()
	icons.add_theme_constant_override("separation", 4)
	box.add_child(icons)
	for reagent in design.reagents:
		CandlelitStyles.add_picture(icons, reagent.icon, Vector2(ICON, ICON))
	var missing := missing_text(design)
	if not missing.is_empty():
		CandlelitStyles.add_label(box, "Needs %s" % missing, CandlelitStyles.SOFT_LABEL)
		return
	var loss: String = _loss_of.call(design.reagents)
	if not loss.is_empty():
		CandlelitStyles.add_label(box, "Loses %s" % loss, CandlelitStyles.SOFT_LABEL)
	for entry: Array in [["Make it again", repeat_wanted], ["Draw it again", draw_wanted]]:
		var wanted: Signal = entry[1]
		CandlelitStyles.add_button(box, entry[0], wanted.emit.bind(design))
