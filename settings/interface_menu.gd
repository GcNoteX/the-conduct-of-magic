class_name InterfaceMenu
extends PanelContainer

## The "Interface" page of the settings: how the town's screen is laid out and controlled. In the
## town it stands at the side, and every choice shows at once in the game behind it. It saves
## itself through Settings.interface.

signal closed

const WIDTH := 620.0
const SIDE_MARGIN := 60
const HUD_CHOICES: Array[String] = ["Drawer at the side", "Bar along the top", "Notebook and bag"]
const STALL_CHOICES: Array[String] = [
	"Sheet and cards", "Speech bubble and bag", "Shelf at the side"
]
const TITLE_CHOICES: Array[String] = [
	"Your stall at dusk", "Your bench at night", "The town", "On the road"
]
const ARROW_CHOICES: Array[String] = ["Move the map", "Walk"]
const SWITCHES: Dictionary[StringName, String] = {
	&"hurries": "Hurry when walking",
	&"pans_at_edges": "Move the map at the edge of the screen",
	&"eases_panels": "Moving panels and counting numbers",
	&"remembers_open": "Open the town the way I left it",
}
const HINT := "F2 goes through the title pictures, the town layouts or the stall layouts."

var _title_picture: OptionButton
var _hud: OptionButton
var _stall: OptionButton
var _arrows: OptionButton
var _switches: Dictionary[StringName, CheckButton] = {}


func _ready() -> void:
	custom_minimum_size.x = WIDTH
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 18)
	margin.add_child(column)
	var title := Label.new()
	title.text = "Interface"
	title.theme_type_variation = &"HeaderLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var wishes := Settings.interface
	_title_picture = _add_choice(
		column,
		"Title screen",
		TITLE_CHOICES,
		func(i: int) -> void: wishes.title = i as InterfacePreferences.Title
	)
	_hud = _add_choice(
		column,
		"Town layout",
		HUD_CHOICES,
		func(i: int) -> void: wishes.hud = i as InterfacePreferences.Hud
	)
	_stall = _add_choice(
		column,
		"Stall layout",
		STALL_CHOICES,
		func(i: int) -> void: wishes.stall = i as InterfacePreferences.Stall
	)
	_arrows = _add_choice(
		column, "Arrow keys", ARROW_CHOICES, func(i: int) -> void: wishes.walks_with_keys = i == 1
	)
	for key in SWITCHES:
		_add_switch(column, key)
	var hint := Label.new()
	hint.text = HINT
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.modulate.a = 0.7
	column.add_child(hint)
	var back := Button.new()
	back.text = "Back"
	back.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back.pressed.connect(closed.emit)
	column.add_child(back)
	back.grab_focus.call_deferred()
	wishes.changed.connect(_refresh)
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()


## Adds the button that opens this page to the settings menu, in place of its own `panel`
static func add_to(column: VBoxContainer, menu: Control, panel: Control) -> void:
	var button := Button.new()
	button.text = "Interface"
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(button)
	button.pressed.connect(
		func() -> void:
			var page := InterfaceMenu.new()
			var has_town := menu.get_tree().current_scene is TownScreen
			page.size_flags_horizontal = (
				Control.SIZE_SHRINK_BEGIN if has_town else Control.SIZE_SHRINK_CENTER
			)
			page.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			# A container keeps it as tall as its text, however the lines break
			var frame := MarginContainer.new()
			frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			frame.add_theme_constant_override("margin_left", SIDE_MARGIN if has_town else 0)
			frame.add_child(page)
			menu.add_child(frame)
			panel.hide()
			_show_game(menu, has_town)
			page.closed.connect(
				func() -> void:
					frame.queue_free()
					_show_game(menu, false)
					panel.show()
					button.grab_focus()
			)
	)


## Lets the game show through without the dimming, to compare layouts
static func _show_game(menu: Control, is_shown: bool) -> void:
	for child in menu.get_children():
		if child is ColorRect:
			(child as ColorRect).visible = not is_shown


func _add_choice(
	column: VBoxContainer, text: String, choices: Array[String], action: Callable
) -> OptionButton:
	var row := _add_row(column, text)
	var out := OptionButton.new()
	for choice in choices:
		out.add_item(choice)
	out.item_selected.connect(action)
	row.add_child(out)
	return out


func _add_switch(column: VBoxContainer, key: StringName) -> void:
	var row := _add_row(column, SWITCHES[key])
	var out := CheckButton.new()
	out.toggled.connect(func(is_on: bool) -> void: Settings.interface.set(key, is_on))
	row.add_child(out)
	_switches[key] = out


func _add_row(column: VBoxContainer, text: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	column.add_child(row)
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(label)
	return row


func _refresh() -> void:
	var wishes := Settings.interface
	_title_picture.select(wishes.title)
	_hud.select(wishes.hud)
	_stall.select(wishes.stall)
	_arrows.select(1 if wishes.walks_with_keys else 0)
	for key in _switches:
		_switches[key].set_pressed_no_signal(wishes.get(key))
