@tool
class_name StoryFieldView
extends VBoxContainer

## One property shown as something to write in or pick. Each kind of field extends this: `_build`
## makes it once, `refresh` shows what the story says now, and `write` changes it.

var desk: StoryDesk
var thing: Resource
var field: StoryField

var _label: Label
var _warning: Label


## Makes the right kind of view for a field and puts it in a parent
static func add(
	parent: Node, new_desk: StoryDesk, new_thing: Resource, new_field: StoryField
) -> StoryFieldView:
	var out := _make(new_field.kind)
	out.desk = new_desk
	out.thing = new_thing
	out.field = new_field
	out.add_theme_constant_override("separation", 3)
	out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	out.add_to_group(StoryGroups.FIELDS)
	parent.add_child(out)
	if not new_field.label.is_empty() and not new_field.is_bare:
		out._label = StoryLook.label(out, new_field.label)
	out._build()
	out._warning = CandlelitStyles.add_text(out, "", StoryLook.WARNING_LABEL)
	out._warning.hide()
	out.refresh()
	out.show_problems()
	return out


static func _make(kind: StoryField.Kind) -> StoryFieldView:
	match kind:
		StoryField.Kind.TEXT:
			return StoryTextView.new()
		StoryField.Kind.NUMBER:
			return StoryNumberView.new()
		StoryField.Kind.SWITCH, StoryField.Kind.PARTS, StoryField.Kind.STALLS:
			return StorySwitchView.new()
		StoryField.Kind.PERSON, StoryField.Kind.PICTURE, StoryField.Kind.SHAPE:
			return StoryPickView.new()
		StoryField.Kind.ICON:
			return StoryPickView.new()
	return _make_rest(kind)


static func _make_rest(kind: StoryField.Kind) -> StoryFieldView:
	match kind:
		StoryField.Kind.MARK:
			return StoryMarkView.new()
		StoryField.Kind.MARKS:
			return StoryMarksView.new()
		StoryField.Kind.PLACE:
			return StoryPlaceView.new()
		StoryField.Kind.WANTED:
			return StoryWantedView.new()
	return _make_shop_view(kind)


static func _make_shop_view(kind: StoryField.Kind) -> StoryFieldView:
	match kind:
		StoryField.Kind.CHOICE:
			return StoryChoiceView.new()
		StoryField.Kind.OFFERS:
			return StoryOffersView.new()
		StoryField.Kind.OFFER:
			return StoryOfferRow.new()
	return StoryLineView.new()


func value() -> Variant:
	return thing.get(field.property)


func write(new_value: Variant) -> void:
	# It may be right now; the next look at the whole story says so either way
	_warning.hide()
	desk.document.set_value(thing, field.property, new_value, field.label)


## Shows what the story says now, if it isn't what is shown already
func refresh() -> void:
	pass


## Puts the writer's cursor here
func take_focus() -> void:
	pass


func show_problems() -> void:
	if not field.is_bare:
		_show(desk.problems_of(thing, field.property))


func _show(problems: Array[StoryProblem]) -> void:
	var lines: PackedStringArray = []
	var is_serious := false
	for problem in problems:
		lines.append(problem.text)
		is_serious = is_serious or problem.is_serious()
	# Something half written is no mistake, so it's only said quietly
	_warning.theme_type_variation = (
		StoryLook.WARNING_LABEL if is_serious else StoryLook.NOTE_LABEL
	)
	_warning.text = "\n".join(lines)
	_warning.visible = not lines.is_empty()


func _build() -> void:
	pass
