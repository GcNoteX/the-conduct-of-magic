class_name TownPanel
extends PanelContainer

## A sheet of parchment over the map with a portrait on the left and something to do on the
## right. PlacePanel and QuestPanel fill it in.

signal closed

const WIDTH := 1060.0
const PORTRAIT_SIZE := Vector2(300, 372)

var session: TownSession
## Everything on the right, filled in again whenever something changes
var content: VBoxContainer

var _portrait: TextureRect
var _name: Label
var _calling: Label


func _ready() -> void:
	theme_type_variation = CandlelitStyles.PARCHMENT_PANEL
	custom_minimum_size.x = WIDTH
	mouse_force_pass_scroll_events = false
	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 30)
	add_child(columns)
	var left := VBoxContainer.new()
	columns.add_child(left)
	_portrait = CandlelitStyles.add_picture(left, null, PORTRAIT_SIZE)
	_name = CandlelitStyles.add_label(left, "", CandlelitStyles.INK_HEADING_LABEL)
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_calling = CandlelitStyles.add_label(left, "", CandlelitStyles.INK_SOFT_LABEL)
	_calling.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)
	columns.add_child(content)


func show_person(person: PersonDefinition) -> void:
	_portrait.texture = person.portrait
	_name.text = person.display_name
	_calling.text = person.calling


func add_leave_button(text: String) -> void:
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(gap)
	var leave := CandlelitStyles.add_button(
		content, text, PressGuard.wrap(closed.emit), CandlelitStyles.LEAVE_BUTTON
	)
	leave.custom_minimum_size.y = 54
