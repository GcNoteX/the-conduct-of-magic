class_name ReagentTray
extends VBoxContainer

## The reagents to insert and the ones already in, in order. The buttons stay put while things
## change, so a second click always lands on the same one.

signal insert_wanted(reagent: ReagentDefinition)
signal take_out_wanted(index: int)
## The mouse is over a reagent, or over none
signal looked_at(reagent: ReagentDefinition)

const TITLE := "Insert reagents"
const COLUMNS := 2
## Remembers on each slot's button which reagent is in it
const IN_SLOT := &"in_slot"
const ICON := 50
const SLOT_ICON := 30
## Darker rather than see-through, so the words stay readable on any background
const DIM := Color(0.66, 0.64, 0.7)

var heading_style := CandlelitStyles.HEADING_LABEL

var _stock: Dictionary[ReagentDefinition, int] = {}
var _buttons: Dictionary[ReagentDefinition, Button] = {}
var _slots: Array[Button] = []
var _grid: GridContainer
var _slot_box: BoxContainer
## One narrow column that leaves out what each reagent does
var _slim := false


func _ready() -> void:
	add_theme_constant_override("separation", 9)


func open(stock: Dictionary[ReagentDefinition, int], slots: int, slim: bool) -> void:
	_stock = stock
	_slim = slim
	CandlelitStyles.clear(self)
	_buttons.clear()
	_slots.clear()
	CandlelitStyles.add_label(self, "Reagents" if slim else TITLE, heading_style)
	_grid = GridContainer.new()
	_grid.columns = 1 if slim else COLUMNS
	add_child(_grid)
	var number := 0
	for reagent in stock:
		number += 1
		_buttons[reagent] = _add_reagent(reagent, number)
	if stock.is_empty():
		CandlelitStyles.add_text(self, "You have no reagents.", CandlelitStyles.SOFT_LABEL)
	_slot_box = VBoxContainer.new() if slim else HBoxContainer.new()
	add_child(_slot_box)
	for i in slots:
		var slot := CandlelitStyles.add_button(_slot_box, "", take_out_wanted.emit.bind(i))
		slot.custom_minimum_size = Vector2(0, 46)
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.expand_icon = true
		slot.add_theme_constant_override("icon_max_width", SLOT_ICON)
		slot.clip_text = true
		slot.resized.connect(_name_slots)
		_slots.append(slot)


func refresh(board: EnchantingBoard) -> void:
	var inserted := EnchantingDesign.count(board.reagents)
	for reagent in _buttons:
		var left: int = _stock[reagent] - inserted.get(reagent, 0)
		var button := _buttons[reagent]
		if _slim:
			button.text = "%s ×%d" % [reagent.display_name, left]
		else:
			button.text = "%s, %d left\n%s" % [reagent.display_name, left, reagent.summary]
		# It stays readable and can still be pressed, which then says why nothing goes in
		button.modulate = Color.WHITE if left > 0 and board.can_insert() else DIM
	for i in _slots.size():
		var is_filled := i < board.reagents.size()
		_slots[i].disabled = not is_filled
		_slots[i].icon = board.reagents[i].icon if is_filled else null
		_slots[i].set_meta(IN_SLOT, board.reagents[i].display_name if is_filled else "")
	_name_slots()


## The reagent a number key stands for, counting from 1, or null
func numbered(number: int) -> ReagentDefinition:
	var all := _stock.keys()
	return all[number - 1] if number >= 1 and number <= all.size() else null


## Shakes its head when something can't go in
func refuse(reagent: ReagentDefinition) -> void:
	if EnchantingOptions.less_motion() or not _buttons.has(reagent):
		return
	var button := _buttons[reagent]
	button.pivot_offset = button.size / 2.0
	var shake := button.create_tween()
	for angle: float in [0.012, -0.012, 0.006, 0.0]:
		shake.tween_property(button, "rotation", angle, 0.05)


## Where the reagents are on the screen, for pointing at them
func reagents_rect() -> Rect2:
	return get_global_rect() if _buttons.is_empty() else _grid.get_global_rect()


## "Take out ruby", or just a cross and the name on all of them if one is too narrow for that
func _name_slots() -> void:
	var is_narrow := false
	for slot in _slots:
		var reagent: String = slot.get_meta(IN_SLOT, "")
		slot.text = "Empty" if reagent.is_empty() else "Take out %s" % reagent.to_lower()
		slot.tooltip_text = "" if reagent.is_empty() else slot.text
		var room := slot.size.x - slot.get_theme_stylebox(&"normal").get_minimum_size().x
		var font := slot.get_theme_font(&"font")
		var font_size := slot.get_theme_font_size(&"font_size")
		var width := font.get_string_size(slot.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		if width > room - SLOT_ICON * 1.5:
			is_narrow = true
	if is_narrow:
		for slot in _slots:
			var reagent: String = slot.get_meta(IN_SLOT, "")
			slot.text = "Empty" if reagent.is_empty() else "✕ %s" % reagent


func _add_reagent(reagent: ReagentDefinition, number: int) -> Button:
	var button := CandlelitStyles.add_button(_grid, "", insert_wanted.emit.bind(reagent))
	button.icon = reagent.icon
	button.expand_icon = true
	button.clip_text = true
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_constant_override("icon_max_width", ICON)
	button.custom_minimum_size = Vector2(0, 60 if _slim else 72)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.mouse_entered.connect(looked_at.emit.bind(reagent))
	button.mouse_exited.connect(looked_at.emit.bind(null))
	var key := CandlelitStyles.add_label(button, str(number), CandlelitStyles.SOFT_LABEL)
	key.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, 8)
	key.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	key.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return button
