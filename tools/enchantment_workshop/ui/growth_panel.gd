@tool
class_name GrowthPanel
extends VBoxContainer

## A binding to try things on: pick an essence and add reagents, and watch it grow

const MOST_TILE := 54.0

## Where the essence can't be picked, because it is the one being worked on
var essence_is_fixed := false

var _library: WorkshopLibrary
## The ids of what was picked, so a changed draft stays picked
var _essence_id: StringName = &""
var _row: Array[StringName] = []
var _essences: HFlowContainer
var _reagents: HFlowContainer
var _slots: HBoxContainer
var _view: GrowthView
var _words: Label
var _wells: Button


func _init(library: WorkshopLibrary) -> void:
	_library = library


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_essences = WorkshopStyle.add_flow(self, 6)
	_view = GrowthView.new()
	_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(_view)
	var under := WorkshopStyle.add_row(self)
	_words = WorkshopStyle.add_small(under, "")
	_words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_wells = WorkshopStyle.add_switch(
		under, "Show the triangles", func(on: bool) -> void: _view.show_wells = on
	)
	CandlelitStyles.add_button(under, "Grow again", func() -> void: _view.play())
	_slots = WorkshopStyle.add_row(self)
	_reagents = WorkshopStyle.add_flow(self, 6)


## Starts on a row of reagents, by id
func start(essence_id: StringName, row: Array[StringName]) -> void:
	_essence_id = essence_id
	_row = row
	refresh(true)


func refresh(play: bool = false) -> void:
	var essence := _essence()
	if essence == null:
		return
	_essence_id = essence.id
	_row = _row.filter(
		func(id: StringName) -> bool: return _library.find_id(WorkshopItem.Kind.REAGENT, id) != null
	)
	_row = _row.slice(0, maxi(0, essence.max_reagents))
	_build_essences(essence)
	_build_reagents(essence)
	_view.show_row(essence, _reagents_in_row(), play)
	_words.text = _view.describe()
	if _view.changed_count() > 0:
		_words.text += (
			". %s changed by its rule" % PlainWords.count(_view.changed_count(), "node", "nodes")
		)
	_wells.visible = not essence.traits.is_empty()
	_view.show_wells = _wells.button_pressed and _wells.visible


func _essence() -> EssenceDefinition:
	var found := _library.find_id(WorkshopItem.Kind.ESSENCE, _essence_id)
	if found != null:
		return found.draft
	# One without rules shows best what a reagent does
	var all := _library.essences()
	for essence in all:
		if essence.rules.is_empty() and essence.traits.is_empty():
			return essence
	return null if all.is_empty() else all[0]


func _reagents_in_row() -> Array[ReagentDefinition]:
	var out: Array[ReagentDefinition] = []
	for id in _row:
		out.append(_library.find_id(WorkshopItem.Kind.REAGENT, id).draft)
	return out


func _build_essences(now: EssenceDefinition) -> void:
	_essences.visible = not essence_is_fixed
	CandlelitStyles.clear(_essences)
	var all := _library.essences()
	var names := all.map(func(e: EssenceDefinition) -> String: return e.display_name)
	WorkshopStyle.add_choices(_essences, names, all.find(now), _pick_essence.bind(all))


func _pick_essence(index: int, all: Array[EssenceDefinition]) -> void:
	_essence_id = all[index].id
	refresh(true)


func _build_reagents(essence: EssenceDefinition) -> void:
	CandlelitStyles.clear(_slots)
	CandlelitStyles.clear(_reagents)
	var row := _reagents_in_row()
	for i in essence.max_reagents:
		var text := "Empty"
		if i < row.size():
			text = row[i].display_name
		var slot := CandlelitStyles.add_button(_slots, text, _take_out.bind(i))
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.disabled = i >= row.size()
		slot.clip_text = true
		slot.custom_minimum_size.y = WorkshopStyle.px(44)
		if i < row.size():
			slot.tooltip_text = "Take it out"
			_add_icon(slot, row[i], 30)
	for reagent in _library.reagents():
		var button := CandlelitStyles.add_button(
			_reagents, reagent.display_name, _insert.bind(reagent.id)
		)
		button.tooltip_text = reagent.summary
		button.disabled = row.size() >= essence.max_reagents
		_add_icon(button, reagent, 38)


func _add_icon(button: Button, reagent: ReagentDefinition, width: float) -> void:
	button.icon = reagent.icon
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", int(WorkshopStyle.px(width)))
	if button.custom_minimum_size.y == 0.0:
		button.custom_minimum_size = WorkshopStyle.size(172, MOST_TILE)


func _insert(id: StringName) -> void:
	_row.append(id)
	refresh(true)


func _take_out(index: int) -> void:
	_row.remove_at(index)
	refresh(true)
