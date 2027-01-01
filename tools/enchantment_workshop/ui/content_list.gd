@tool
class_name ContentList
extends VBoxContainer

## The list on the left of a page: everything of one kind, with a picture, and a dot beside what
## isn't saved

signal picked(item: WorkshopItem)
signal new_asked
signal copy_asked
signal delete_asked

const WIDTH := 262.0
const PICTURE := 62.0

var _library: WorkshopLibrary
var _kind: WorkshopItem.Kind
var _rows: VBoxContainer
var _copy: Button
var _delete: Button


func _init(library: WorkshopLibrary, kind: WorkshopItem.Kind) -> void:
	_library = library
	_kind = kind


func _ready() -> void:
	custom_minimum_size.x = WorkshopStyle.px(WIDTH)
	_rows = WorkshopStyle.add_scroll(self, 6)
	var add := CandlelitStyles.add_button(self, "New", new_asked.emit, CandlelitStyles.GOLD_BUTTON)
	add.tooltip_text = "Start from nothing"
	var row := WorkshopStyle.add_row(self)
	_copy = CandlelitStyles.add_button(row, "Duplicate", copy_asked.emit)
	_copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_delete = CandlelitStyles.add_button(row, "Delete", delete_asked.emit)
	_delete.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func refresh(current: WorkshopItem) -> void:
	CandlelitStyles.clear(_rows)
	for item in _library.of_kind(_kind):
		_add_row(item, item == current)
	_copy.disabled = current == null
	_delete.disabled = current == null


func _add_row(item: WorkshopItem, is_on: bool) -> void:
	var button := CandlelitStyles.add_button(
		_rows, "", picked.emit.bind(item), WorkshopStyle.PICK_BUTTON
	)
	button.toggle_mode = true
	button.button_pressed = is_on
	button.disabled = is_on
	button.add_theme_stylebox_override(
		"disabled", get_theme_stylebox("pressed", WorkshopStyle.PICK_BUTTON)
	)
	button.custom_minimum_size.y = WorkshopStyle.px(PICTURE + 14)
	var words := WorkshopStyle.fill_button(
		button,
		WorkshopStyle.picture_of(item, PICTURE),
		item.title(),
		CandlelitStyles.BRIGHT_GOLD if is_on else CandlelitStyles.CREAM
	)
	button.tooltip_text = item.title()
	var label: Label = words.get_child(0)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if item.is_changed():
		WorkshopStyle.add_small(
			words, "new, not saved" if item.is_new() else "not saved", CandlelitStyles.GOLD
		)
