@tool
class_name StoryPickView
extends StoryFieldView

## Something picked by its picture: a person, a picture file or an enchantment

const GAP := 10.0
const FACE_SIZE := Vector2(58, 58)
const PICTURE_SIZE := Vector2(190, 232)

var _button: Button
var _picture: Control
var _name: Label
var _shown: Resource


func refresh() -> void:
	var now: Resource = value()
	if now == _shown and not _name.text.is_empty():
		_name.text = _name_of(now)
		_make_room()
		return
	_shown = now
	_name.text = _name_of(now)
	_picture.visible = now != null
	_make_room()
	StoryPicker.show_picture(_picture, now)


func take_focus() -> void:
	_open()


func _build() -> void:
	_button = StoryLook.button(self, "", _open, StoryLook.CHIP_BUTTON)
	_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var is_picture := field.kind == StoryField.Kind.PICTURE
	var row := StoryLook.box(_button, int(GAP), not is_picture)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture = Control.new()
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.custom_minimum_size = PICTURE_SIZE if is_picture else FACE_SIZE
	row.add_child(_picture)
	_name = StoryLook.label(row, "", CandlelitStyles.INK_LABEL)
	_name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_name.size_flags_horizontal = (
		Control.SIZE_SHRINK_CENTER if is_picture else Control.SIZE_SHRINK_BEGIN
	)
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = GAP
	row.offset_right = -GAP


## The button doesn't grow with what is laid over it by itself
func _make_room() -> void:
	var size := _name.get_minimum_size()
	var picture := _picture.custom_minimum_size if _picture.visible else Vector2.ZERO
	if field.kind == StoryField.Kind.PICTURE:
		size = Vector2(maxf(size.x, picture.x), size.y + picture.y + GAP)
	elif _picture.visible:
		size = Vector2(size.x + picture.x + GAP, picture.y)
	_button.custom_minimum_size = size + Vector2(20, 10)


func _name_of(now: Resource) -> String:
	if now == null:
		return field.help if not field.help.is_empty() else "Pick somebody"
	if now is Texture2D:
		return now.resource_path.get_file().get_basename()
	return String(now.get(&"display_name"))


func _open() -> void:
	var picker := StoryPicker.new(desk, field.label)
	match field.kind:
		StoryField.Kind.PERSON:
			for person in desk.world().people:
				picker.add_option(person.display_name, person, person, person.calling)
		StoryField.Kind.SHAPE:
			picker.add_option("Nothing", null, null)
			for shape in desk.world().shapes:
				picker.add_option(shape.display_name, shape, shape, shape.summary)
		_:
			picker.is_large = true
			for path in StoryPictures.find(field.prefix):
				picker.add_option(path.get_file().get_basename(), path, load(path))
	picker.picked.connect(_on_picked)
	desk.wants_sheet.emit(picker)


func _on_picked(what: Variant) -> void:
	var now: Variant = load(what) if what is String else what
	write(now)
