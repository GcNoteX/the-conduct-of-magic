@tool
class_name StoryForm
extends RefCounted

## Lays out all the fields of something, one under the other, with small ones side by side, and
## whatever isn't listed in StoryFields folded away under “More”

const SHORT: Array[StoryField.Kind] = [
	StoryField.Kind.NUMBER,
	StoryField.Kind.SWITCH,
	StoryField.Kind.SHAPE,
	StoryField.Kind.PERSON,
	StoryField.Kind.PICTURE,
	StoryField.Kind.PARTS,
	StoryField.Kind.STALLS,
	StoryField.Kind.ICON,
]


static func fill(parent: Node, desk: StoryDesk, thing: Resource) -> void:
	add_fields(parent, desk, thing, StoryFields.of(thing))
	add_fold(parent, desk, thing)


## The same in two columns, with everything up to `last` in the first
static func fill_columns(parent: Node, desk: StoryDesk, thing: Resource, last: StringName) -> void:
	var columns := StoryLook.box(parent, 22, true)
	var fields := StoryFields.of(thing)
	var split := 0
	for i in fields.size():
		if fields[i].property == last:
			split = i + 1
	for part: Array[StoryField] in [fields.slice(0, split), fields.slice(split)]:
		var column := StoryLook.box(columns, 10)
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.custom_minimum_size.x = 100.0
		add_fields(column, desk, thing, part)
	add_fold(parent, desk, thing)


## Some fields, with small ones side by side. Ids are left for the fold.
static func add_fields(
	parent: Node, desk: StoryDesk, thing: Resource, fields: Array[StoryField]
) -> void:
	var row: HBoxContainer = null
	for field in fields:
		if field.kind == StoryField.Kind.ID:
			continue
		if field.kind not in SHORT:
			row = null
			StoryFieldView.add(parent, desk, thing, field)
			continue
		if row == null:
			row = StoryLook.box(parent, 14, true) as HBoxContainer
		StoryFieldView.add(row, desk, thing, field)


## The fields that are rarely needed: ids, and properties StoryFields doesn't list
static func add_fold(parent: Node, desk: StoryDesk, thing: Resource) -> void:
	var fields := StoryFields.of(thing).filter(
		func(f: StoryField) -> bool: return f.kind == StoryField.Kind.ID
	)
	fields.append_array(StoryFields.more(thing))
	if fields.is_empty():
		return
	var button := StoryLook.button(parent, "More…")
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.toggle_mode = true
	var inside := StoryLook.box(parent, 10)
	inside.hide()
	button.toggled.connect(
		func(is_open: bool) -> void:
			inside.visible = is_open
			button.text = "Less" if is_open else "More…"
	)
	for field in fields:
		StoryFieldView.add(inside, desk, thing, field)
