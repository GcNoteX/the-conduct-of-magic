@tool
class_name ReagentPage
extends GrowthPage

## Sets up a reagent: how it grows, and what it looks like

const PICTURES := "res://enchanting/art"

var _summary: LineEdit
var _colour: ColorPickerButton
var _pictures: HFlowContainer


func _make_draft() -> Resource:
	var out := ReagentDefinition.new()
	out.growth = _new_growth(load("res://enchanting/rules/gap_growth.gd"), null)
	out.colour = CandlelitStyles.CREAM
	return out


func _build_fields(card: VBoxContainer) -> void:
	_summary = LineEdit.new()
	_summary.placeholder_text = "What it does, in a few words"
	_summary.text_changed.connect(
		func(text: String) -> void: _change(&"summary", text, "Description", true)
	)
	card.add_child(_summary)
	var row := WorkshopStyle.add_row(card, 12)
	_label(row, "Colour of its lines")
	_colour = ColorPickerButton.new()
	_colour.custom_minimum_size = WorkshopStyle.size(110, 38)
	_colour.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_colour.edit_alpha = false
	_colour.color_changed.connect(
		func(colour: Color) -> void: _change(&"colour", colour, "Colour", true)
	)
	row.add_child(_colour)
	_label(row, "Picture")
	_pictures = WorkshopStyle.add_flow(row, 6)
	_pictures.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _fill_fields() -> void:
	var reagent: ReagentDefinition = item.draft
	_fill_field(_summary, reagent.summary)
	_colour.color = reagent.colour
	CandlelitStyles.clear(_pictures)
	for file in ResourceLoader.list_directory(PICTURES):
		var texture := load(PICTURES.path_join(file)) as Texture2D
		if texture == null:
			continue
		var button := CandlelitStyles.add_button(
			_pictures,
			"",
			func() -> void: _change(&"icon", texture, "Picture"),
			WorkshopStyle.PICK_BUTTON
		)
		button.toggle_mode = true
		button.button_pressed = texture == reagent.icon
		button.icon = texture
		button.expand_icon = true
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.custom_minimum_size = WorkshopStyle.size(58, 50)
		button.tooltip_text = file.get_basename().capitalize()


func _fill_settings() -> void:
	var reagent: ReagentDefinition = item.draft
	var row := WorkshopStyle.add_row(_settings, 12)
	_add_heading(row, "How it grows")
	var picker := _add_kind_picker(row, &"GrowthPattern", reagent.growth, _pick_growth)
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if reagent.growth == null:
		return
	var fields := SettingFields.new(_library.node_types)
	_settings.add_child(fields)
	fields.show_part(reagent.growth)
	fields.set_to.connect(_set_growth)


func _fill_facts() -> void:
	var sellers := TownUses.sellers(_library.town, item.draft.id)
	if sellers.is_empty():
		_add_fact("Nobody sells it.", WorkshopStyle.QUIET)
	for seller in sellers:
		_add_fact(seller)
	var study := _runner.study
	if study == null or item.draft not in study.reagents:
		return
	var needed: PackedStringArray = []
	var useful: PackedStringArray = []
	for shape in study.shapes:
		if study.is_needed(item.draft, shape):
			needed.append(shape.display_name)
		elif study.is_useful(item.draft, shape):
			useful.append(shape.display_name)
	if not needed.is_empty():
		_add_fact("%s can’t be made without it." % PlainWords.list(needed))
	if not useful.is_empty():
		_add_fact("It can help with %s." % PlainWords.list(useful))


func _start_row() -> Array[StringName]:
	return [item.draft.id]


func _pick_growth(script: Script) -> void:
	var growth := _new_growth(script, item.draft.growth)
	_library.history.edit(
		item, "How it grows", func(r: ReagentDefinition) -> void: r.growth = growth
	)


func _set_growth(field: StringName, value: Variant) -> void:
	_library.history.edit(
		item,
		PlainWords.of_field(field),
		func(r: ReagentDefinition) -> void: r.growth.set(field, value)
	)


## A way to grow that keeps whatever settings the old one shared with it
func _new_growth(script: Script, old: GrowthPattern) -> GrowthPattern:
	var out: GrowthPattern = script.new()
	for field in ContentSignature.fields(out):
		if old != null and field in old:
			out.set(field, old.get(field))
		elif field == &"plain":
			out.set(field, _library.plain())
		elif field == &"element":
			out.set(field, _library.node_types[-1])
	return out


func _label(parent: Node, text: String) -> void:
	var out := WorkshopStyle.add_small(parent, text)
	out.autowrap_mode = TextServer.AUTOWRAP_OFF
	out.size_flags_vertical = Control.SIZE_SHRINK_CENTER
