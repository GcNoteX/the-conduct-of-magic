@tool
class_name StoryWantedView
extends StoryFieldView

## What somebody asks for, in a line with its picture, and how it can be made

const ICON := Vector2(54, 54)

var _icon: Control
var _words: Label
var _making: Label
var _shown := ""


func refresh() -> void:
	var wanted: WantedGoods = value()
	var now := StorySnapshot.text_of(wanted) if wanted != null else "nothing"
	if now == _shown:
		return
	_shown = now
	_icon.visible = wanted != null
	if wanted == null or (wanted.goods == null and wanted.wish == null):
		_words.text = field.help
		_icon.hide()
		_making.hide()
		return
	_words.text = wanted.describe()
	_show_icon(wanted)
	_show_making()


## Once the story has been read through, as shops may have changed on another page
func show_problems() -> void:
	super()
	_show_making()


func take_focus() -> void:
	_open()


func _build() -> void:
	var slip := StoryLook.panel(self, CandlelitStyles.SLIP_PANEL)
	var row := StoryLook.box(slip, 12, true)
	_icon = Control.new()
	_icon.custom_minimum_size = ICON
	row.add_child(_icon)
	var lines := StoryLook.box(row, 0)
	lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	_words = CandlelitStyles.add_text(lines, "", CandlelitStyles.INK_LABEL)
	_making = CandlelitStyles.add_text(lines, "", StoryLook.SMALL_INK_LABEL)
	var change := StoryLook.button(row, "Change…", _open, StoryLook.CHIP_BUTTON)
	change.size_flags_vertical = Control.SIZE_SHRINK_CENTER


func _show_icon(wanted: WantedGoods) -> void:
	var picture: Resource = wanted.goods
	if picture == null:
		var items := desk.checker.recipes.items_for(wanted)
		picture = items[0] if not items.is_empty() else null
	if picture == null and not wanted.wish.wanted.is_empty():
		picture = wanted.wish.wanted[0]
	StoryPicker.show_picture(_icon, picture)


func _show_making() -> void:
	var wanted: WantedGoods = value()
	var recipes := desk.checker.recipes
	_making.visible = (
		wanted != null and wanted.wish != null and recipes.problem_with(wanted).is_empty()
	)
	if _making.visible:
		_making.text = "For example: %s" % recipes.describe_making(wanted)


func _open() -> void:
	desk.wants_sheet.emit(StoryWantedSheet.new(desk, thing, field))
