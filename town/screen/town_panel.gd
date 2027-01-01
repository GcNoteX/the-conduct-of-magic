@tool
class_name TownPanel
extends PanelContainer

## A sheet of parchment over the map with a portrait on the left and something to do on the
## right. PlacePanel and QuestPanel fill it in.

signal closed

const WIDTH := 1060.0
const PORTRAIT_SIZE := Vector2(300, 372)
const SMALLEST_PORTRAIT := 120.0
const COLUMN_GAP := 30
## Kept free beside the panel where there is little room
const SIDE_GAP := 32.0

var session: TownSession
## How wide the part of the screen is that the panel has to itself
var room := INF:
	set(value):
		room = value
		if content != null:
			_fit()
## Everything on the right, filled in again whenever something changes
var content: VBoxContainer

var _person: VBoxContainer
var _portrait: TextureRect
var _name: Label
var _calling: Label


func _ready() -> void:
	theme_type_variation = CandlelitStyles.PARCHMENT_PANEL
	custom_minimum_size.x = WIDTH
	mouse_force_pass_scroll_events = false
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", COLUMN_GAP)
	add_child(columns)
	_person = VBoxContainer.new()
	columns.add_child(_person)
	_portrait = CandlelitStyles.add_picture(_person, null, PORTRAIT_SIZE)
	_name = CandlelitStyles.add_label(_person, "", CandlelitStyles.INK_HEADING_LABEL)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_calling = CandlelitStyles.add_label(_person, "", CandlelitStyles.INK_SOFT_LABEL)
	_calling.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)
	columns.add_child(content)
	content.minimum_size_changed.connect(_fit)


## Makes the portrait smaller where there is less room, such as beside a drawer, and leaves it
## out where there is none
func _fit() -> void:
	var most := room - SIDE_GAP
	var edges := get_theme_stylebox("panel").get_minimum_size().x + COLUMN_GAP
	var left_over := most - edges - content.get_combined_minimum_size().x
	var names := maxf(_name.get_minimum_size().x, _calling.get_minimum_size().x)
	_person.visible = left_over >= maxf(names, SMALLEST_PORTRAIT)
	var width := clampf(left_over, SMALLEST_PORTRAIT, PORTRAIT_SIZE.x)
	_portrait.custom_minimum_size = PORTRAIT_SIZE * (width / PORTRAIT_SIZE.x)
	custom_minimum_size.x = minf(WIDTH, most)


func show_person(person: PersonDefinition) -> void:
	_portrait.texture = person.portrait
	_name.text = person.display_name
	_calling.text = person.calling
	_fit()


func add_leave_button(text: String) -> void:
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(gap)
	var leave := CandlelitStyles.add_button(
		content, text, PressGuard.wrap(closed.emit), CandlelitStyles.LEAVE_BUTTON
	)
	leave.custom_minimum_size.y = 54
