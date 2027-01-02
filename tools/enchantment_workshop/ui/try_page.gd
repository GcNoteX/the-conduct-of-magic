@tool
class_name TryPage
extends VBoxContainer

## Opens the real enchanting screen with whatever is ticked here, as it is now, saved or not

signal trial_asked(trial: WorkshopTrial)

var _library: WorkshopLibrary
var _columns: HBoxContainer
var _go: Button
var _hint: Label
## The ids of what is switched off. New things start switched on.
var _off: Dictionary[StringName, bool] = {}
## The picked item, or null to use a bare essence
var _goods: GoodsDefinition
var _essence_id: StringName = &""


func _init(library: WorkshopLibrary) -> void:
	_library = library


func _ready() -> void:
	_pick_first()
	add_theme_constant_override("separation", int(WorkshopStyle.px(14)))
	_columns = WorkshopStyle.add_row(self, 18)
	_columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var under := WorkshopStyle.add_row(self, 18)
	_hint = CandlelitStyles.add_text(under, "")
	_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_go = CandlelitStyles.add_button(
		under, "Open the enchanting screen", _ask, CandlelitStyles.GOLD_BUTTON
	)
	_go.custom_minimum_size = WorkshopStyle.size(420, 64)
	visibility_changed.connect(refresh)
	refresh()


func refresh() -> void:
	if not is_visible_in_tree():
		return
	CandlelitStyles.clear(_columns)
	_check()
	_add_items(_add_column("What to enchant"))
	_add_ticks(_add_column("Reagents to have"), _library.of_kind(WorkshopItem.Kind.REAGENT))
	_add_ticks(_add_column("Enchantments to know"), _library.of_kind(WorkshopItem.Kind.ENCHANTMENT))


func _pick_first() -> void:
	var essences := _library.essences()
	if essences.is_empty():
		return
	_essence_id = essences[0].id
	var things := TownUses.goods_of(_essence_id)
	_goods = null if things.is_empty() else things[0]


func _add_column(heading: String) -> VBoxContainer:
	var card := WorkshopStyle.add_card(_columns, heading)
	(card.get_parent() as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return WorkshopStyle.add_scroll(card, 6)


func _add_items(column: VBoxContainer) -> void:
	var group := ButtonGroup.new()
	for essence in _library.essences():
		var title := CandlelitStyles.add_label(column, essence.display_name)
		title.add_theme_color_override("font_color", CandlelitStyles.GOLD)
		var flow := WorkshopStyle.add_flow(column, 6)
		for thing: GoodsDefinition in TownUses.goods_of(essence.id) + [null]:
			var button := CandlelitStyles.add_button(
				flow,
				"Just the %s" % essence.display_name.to_lower() if thing == null else "",
				_pick.bind(thing, essence.id),
				WorkshopStyle.PICK_BUTTON
			)
			button.toggle_mode = true
			button.button_group = group
			button.button_pressed = _essence_id == essence.id and _goods == thing
			button.custom_minimum_size.y = WorkshopStyle.px(72)
			if thing != null:
				button.tooltip_text = thing.display_name
				button.icon = thing.icon
				button.expand_icon = true
				button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
				button.custom_minimum_size.x = WorkshopStyle.px(80)


func _add_ticks(column: VBoxContainer, items: Array[WorkshopItem]) -> void:
	for item in items:
		var is_ready := ContentProblems.can_be_saved(item, _library)
		var button := WorkshopStyle.add_switch(column, "", _switch.bind(item.draft.id))
		button.disabled = not is_ready
		button.tooltip_text = item.draft.summary if is_ready else "It isn’t finished yet"
		button.set_pressed_no_signal(is_ready and not _off.has(item.draft.id))
		button.custom_minimum_size.y = WorkshopStyle.px(78)
		WorkshopStyle.fill_button(button, WorkshopStyle.picture_of(item, 62), item.title())


func _pick(thing: GoodsDefinition, essence_id: StringName) -> void:
	_goods = thing
	_essence_id = essence_id
	_check()


func _switch(on: bool, id: StringName) -> void:
	if on:
		_off.erase(id)
	else:
		_off[id] = true
	_check()


func _ticked(kind: WorkshopItem.Kind) -> Array[WorkshopItem]:
	return _library.of_kind(kind).filter(
		func(item: WorkshopItem) -> bool:
			return not _off.has(item.draft.id) and ContentProblems.can_be_saved(item, _library)
	)


func _check() -> void:
	if _library.find_id(WorkshopItem.Kind.ESSENCE, _essence_id) == null:
		# Deleted, or known by another id since it got a name
		_pick_first()
	var reagents := _ticked(WorkshopItem.Kind.REAGENT).size()
	var shapes := _ticked(WorkshopItem.Kind.ENCHANTMENT).size()
	_go.disabled = reagents == 0 or shapes == 0 or _library.essences().is_empty()
	if _go.disabled:
		_hint.text = "Pick at least one reagent and one enchantment."
		return
	_hint.text = (
		"%s, with %s and %s, as they are here, saved or not. Reagents never run out."
		% [_title(), PlainWords.count(reagents, "reagent"), PlainWords.count(shapes, "enchantment")]
	)


func _title() -> String:
	if _goods != null:
		return _goods.display_name
	var essence := _library.find_id(WorkshopItem.Kind.ESSENCE, _essence_id)
	return "" if essence == null else essence.title()


func _ask() -> void:
	var out := WorkshopTrial.new()
	var essence := _library.find_id(WorkshopItem.Kind.ESSENCE, _essence_id)
	out.title = _title()
	out.essence = essence.draft.duplicate(true)
	for item in _ticked(WorkshopItem.Kind.REAGENT):
		out.reagents.append(item.draft.duplicate(true))
	for item in _ticked(WorkshopItem.Kind.ENCHANTMENT):
		out.shapes.append(item.draft.duplicate(true))
	trial_asked.emit(out)
