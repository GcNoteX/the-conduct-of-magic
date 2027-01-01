class_name BagSection
extends VBoxContainer

## The bag: how full it is, ways to sort and filter it, a tile for each slot, and what can be
## done with the thing that was clicked. Every layout of the HUD uses it.

const TILE := 104.0
const DIMMED := Color(1, 1, 1, 0.25)
const COVERED := Color(1, 1, 1, 0.35)
const EMPTY := "Your bag is empty."
const HOW_TO_USE := "Click something in your bag to use it."
## Room for the longest description and its buttons, so picking something moves nothing
const ACTIONS_HEIGHT := 104.0

var ledger: HudLedger
## Whether it lies on parchment instead of on dark
var is_on_paper := false
var columns := 4

var _title: Label
var _order_button: Button
var _filter_button: Button
var _grid: GridContainer
var _actions: HBoxContainer
## What is shown now, to leave it alone while nothing changes
var _shown: Array = []
## The thing the player was asked about before throwing it away
var _asked_about: CarriedGoods


func _ready() -> void:
	var heading := (
		CandlelitStyles.INK_HEADING_LABEL if is_on_paper else CandlelitStyles.HEADING_LABEL
	)
	var top := HFlowContainer.new()
	top.add_theme_constant_override("h_separation", 10)
	add_child(top)
	_title = CandlelitStyles.add_label(top, "", heading)
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_order_button = CandlelitStyles.add_button(top, "", _cycle_order, _small_button())
	_order_button.tooltip_text = "How the bag is sorted"
	_filter_button = CandlelitStyles.add_button(top, "", _cycle_filter, _small_button())
	_filter_button.tooltip_text = "What to show. Everything else is dimmed."
	theme_changed.connect(_keep_buttons_steady)
	_keep_buttons_steady()
	_grid = GridContainer.new()
	_grid.columns = columns
	add_child(_grid)
	_actions = HBoxContainer.new()
	_actions.custom_minimum_size.y = ACTIONS_HEIGHT
	add_child(_actions)


func refresh() -> void:
	var bag := ledger.session.run.bag
	if ledger.picked not in bag.contents:
		ledger.picked = null
	_title.text = ledger.bag_title()
	_order_button.text = HudLedger.ORDER_NAMES[Settings.interface.bag_order]
	_filter_button.text = HudLedger.FILTER_NAMES[Settings.interface.bag_filter]
	var showing: Array = [ledger.picked, Settings.interface.bag_filter]
	for carried in ledger.items():
		showing.append_array([carried, carried.count, carried.design])
	if showing == _shown:
		return
	_shown = showing
	_asked_about = null
	_build_tiles()
	_build_actions()


func _cycle_order() -> void:
	ledger.cycle_order()


func _cycle_filter() -> void:
	ledger.cycle_filter()


## Gives both buttons the room of their longest word, so neither moves while the other changes
func _keep_buttons_steady() -> void:
	for pair: Array in [
		[_order_button, HudLedger.ORDER_NAMES], [_filter_button, HudLedger.FILTER_NAMES]
	]:
		var button: Button = pair[0]
		var names: Dictionary = pair[1]
		var font := button.get_theme_font("font")
		var font_size := button.get_theme_font_size("font_size")
		var widest := 0.0
		for name_of_it: String in names.values():
			var wide := font.get_string_size(name_of_it, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
			widest = maxf(widest, wide.x)
		button.custom_minimum_size.x = (
			ceilf(widest) + button.get_theme_stylebox("normal").get_minimum_size().x
		)


func _small_button() -> StringName:
	return CandlelitStyles.SLIP_BUTTON if is_on_paper else CandlelitStyles.SMALL_BUTTON


func _soft_label() -> StringName:
	return CandlelitStyles.INK_SOFT_LABEL if is_on_paper else CandlelitStyles.SOFT_LABEL


func _build_tiles() -> void:
	CandlelitStyles.clear(_grid)
	for carried in ledger.items():
		_add_tile(carried)
	for i in TownBag.SLOTS - ledger.session.run.bag.used_slots():
		var empty := Panel.new()
		empty.custom_minimum_size = Vector2(TILE, TILE)
		empty.add_theme_stylebox_override("panel", get_theme_stylebox("disabled", _small_button()))
		_grid.add_child(empty)


## Big things show as one tile for each slot they take
func _add_tile(carried: CarriedGoods) -> void:
	for i in carried.goods.slots:
		var tile := CandlelitStyles.add_button(
			_grid, "", ledger.pick.bind(carried), _small_button()
		)
		tile.custom_minimum_size = Vector2(TILE, TILE)
		tile.tooltip_text = carried.describe()
		var picture := CandlelitStyles.add_picture(tile, carried.goods.icon, Vector2.ZERO)
		picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, 0, 6)
		if i > 0:
			picture.modulate = COVERED
		if not ledger.is_shown(carried):
			tile.modulate = DIMMED
		if carried == ledger.picked:
			tile.add_theme_stylebox_override("normal", tile.get_theme_stylebox("pressed"))
		var mark := "%d" % carried.count if carried.goods.stack > 1 else ""
		if carried.design != null:
			mark = "✦"
		var label := CandlelitStyles.add_label(tile, mark)
		label.add_theme_color_override("font_outline_color", CandlelitStyles.NIGHT)
		label.add_theme_constant_override("outline_size", 10)
		label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, 0, 10)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM


func _build_actions() -> void:
	CandlelitStyles.clear(_actions)
	var picked := ledger.picked
	if picked == null:
		var is_empty := ledger.session.run.bag.contents.is_empty()
		var words := EMPTY if is_empty else HOW_TO_USE
		_add_words(words)
		return
	if picked == _asked_about:
		_ask_to_throw_away(picked)
		return
	_add_words(picked.describe())
	if picked.can_be_enchanted():
		_add_action(
			"Enchant", ledger.wants_to_enchant.emit.bind(picked), CandlelitStyles.GOLD_BUTTON
		)
	_add_action("Throw away", _ask.bind(picked), _plain_button())


func _ask(carried: CarriedGoods) -> void:
	_asked_about = carried
	_build_actions()


func _ask_to_throw_away(carried: CarriedGoods) -> void:
	_add_words("Throw it away for good?")
	if carried.count > 1:
		_add_action("One", PressGuard.wrap(ledger.throw_away.bind(carried, 1)), _plain_button())
	_add_action(
		"All %d" % carried.count if carried.count > 1 else "Yes",
		PressGuard.wrap(ledger.throw_away.bind(carried, carried.count)),
		CandlelitStyles.LEAVE_BUTTON
	)
	_add_action("Keep", _ask.bind(null), _plain_button())


func _plain_button() -> StringName:
	return CandlelitStyles.INK_BUTTON if is_on_paper else &""


func _add_words(text: String) -> void:
	var words := CandlelitStyles.add_text(_actions, text, _soft_label())
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_BEGIN


func _add_action(text: String, action: Callable, variation: StringName) -> void:
	var button := CandlelitStyles.add_button(_actions, text, action, variation)
	button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
