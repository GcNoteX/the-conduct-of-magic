@tool
class_name EssencePage
extends GrowthPage

## Sets up an essence: how many reagents it takes, its rules, and the traits it can give

const MOST_REAGENTS := 5

var _summary: TextEdit
var _count: SpinBox


func _make_draft() -> Resource:
	return EssenceDefinition.new()


func _build() -> void:
	super()
	_panel.essence_is_fixed = true


func _build_fields(card: VBoxContainer) -> void:
	_summary = TextEdit.new()
	_summary.placeholder_text = "Its rule, in a sentence or two for the player"
	_summary.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_summary.custom_minimum_size.y = WorkshopStyle.px(92)
	_summary.text_changed.connect(
		func() -> void: _change(&"summary", _summary.text, "Description", true)
	)
	card.add_child(_summary)
	var row := WorkshopStyle.add_row(card, 12)
	var label := CandlelitStyles.add_label(row, "How many reagents it takes")
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_count = SpinBox.new()
	_count.min_value = 1
	_count.max_value = MOST_REAGENTS
	_count.custom_minimum_size.x = WorkshopStyle.px(110)
	_count.value_changed.connect(
		func(value: float) -> void: _change(&"max_reagents", int(value), "Reagents", true)
	)
	row.add_child(_count)


func _fill_fields() -> void:
	var essence: EssenceDefinition = item.draft
	_fill_field(_summary, essence.summary)
	_count.set_value_no_signal(essence.max_reagents)


func _fill_settings() -> void:
	var essence: EssenceDefinition = item.draft
	_add_heading(_settings, "Rules")
	for i in essence.rules.size():
		var row := WorkshopStyle.add_row(_settings, 8)
		var words := WorkshopStyle.add_small(
			row, PlainWords.of_part(essence.rules[i].get_script().get_global_name())
		)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		CandlelitStyles.add_button(
			row, "Remove", _take_from.bind(&"rules", i), WorkshopStyle.QUIET_BUTTON
		)
		var fields := SettingFields.new(_library.node_types)
		_settings.add_child(fields)
		fields.show_part(essence.rules[i])
		fields.set_to.connect(_set_in.bind(&"rules", i))
	for kind in PlainWords.kinds_of(&"EssenceRule"):
		CandlelitStyles.add_button(
			_settings,
			"Add a rule: %s" % PlainWords.of_part(kind.name).to_lower(),
			_add_rule.bind(kind.script)
		)
	_add_heading(_settings, "Traits")
	for i in essence.traits.size():
		_add_trait_fields(essence.traits[i], i)
	CandlelitStyles.add_button(_settings, "Add a trait", _add_trait)


func _add_trait_fields(t: TraitRule, index: int) -> void:
	var row := WorkshopStyle.add_row(_settings, 8)
	var title := WorkshopStyle.add_small(row, "Trait %d" % (index + 1), CandlelitStyles.CREAM)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	CandlelitStyles.add_button(
		row, "Remove", _take_from.bind(&"traits", index), WorkshopStyle.QUIET_BUTTON
	)
	var fields := SettingFields.new(_library.node_types)
	_settings.add_child(fields)
	fields.show_part(t, [&"id"])
	fields.set_to.connect(_set_in.bind(&"traits", index))
	fields.typed.connect(_type_in.bind(index))


func _fill_facts() -> void:
	var things := TownUses.goods_of(item.draft.id)
	if things.is_empty():
		_add_fact("Nothing is made of it yet.", WorkshopStyle.QUIET)
	else:
		var names: PackedStringArray = []
		for thing in things:
			names.append(thing.display_name)
		_add_fact("Made of it: %s." % PlainWords.list(names))
	var study := _runner.study
	if study == null or study.find_essence(item.draft) == null:
		return
	var essence := study.find_essence(item.draft)
	var orders := study.on(essence)
	for shape in study.shapes:
		_add_fact(
			(
				"%s: %d of %d orders"
				% [shape.display_name, study.working(shape, essence).size(), orders.size()]
			)
		)
	for t in essence.traits:
		var can := orders.filter(func(o: StudiedOrder) -> bool: return t in o.traits).size()
		_add_fact("%s can be reached with %d of %d orders" % [t.display_name, can, orders.size()])


func _start_essence() -> StringName:
	return item.draft.id


func _start_row() -> Array[StringName]:
	var out: Array[StringName] = []
	for reagent in _library.reagents().slice(0, item.draft.max_reagents):
		out.append(reagent.id)
	out.reverse()
	return out


func _add_rule(script: Script) -> void:
	var rule: EssenceRule = script.new()
	_library.history.edit(
		item, "Add a rule", func(e: EssenceDefinition) -> void: e.rules.append(rule)
	)


func _add_trait() -> void:
	var t := TraitRule.new()
	t.element = _library.node_types[-1]
	_library.history.edit(
		item, "Add a trait", func(e: EssenceDefinition) -> void: e.traits.append(t)
	)


func _take_from(list: StringName, index: int) -> void:
	_library.history.edit(
		item,
		"Remove a %s" % String(list).trim_suffix("s"),
		func(e: EssenceDefinition) -> void: e.get(list).remove_at(index)
	)


func _set_in(field: StringName, value: Variant, list: StringName, index: int) -> void:
	_library.history.edit(
		item,
		PlainWords.of_field(field),
		func(e: EssenceDefinition) -> void: (e.get(list)[index] as Resource).set(field, value)
	)


func _type_in(field: StringName, text: String, index: int) -> void:
	# The game tells traits apart by id, which comes from the name until the trait has been saved
	var id: StringName = item.draft.traits[index].id
	var saved := item.saved as EssenceDefinition
	var is_known := (
		saved != null and saved.traits.any(func(t: TraitRule) -> bool: return t.id == id)
	)
	_is_typing = true
	_library.history.edit(
		item,
		PlainWords.of_field(field),
		func(e: EssenceDefinition) -> void:
			e.traits[index].set(field, text)
			if field == &"display_name" and not is_known:
				e.traits[index].id = text.to_snake_case(),
		"trait %d %s" % [index, field]
	)
	_is_typing = false
