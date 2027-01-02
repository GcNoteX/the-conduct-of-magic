class_name MainMenu
extends Control

## The title screen: continue the saved run, start a new one, open the Lab or settings, or
## quit. F2 goes through the title pictures.

## Weaving and inscribing on a limited stock, without playing a day (plan 0013)
const LAB_SCENE := "res://lab/lab.tscn"
const PRACTICE_SCENE := "res://enchanting/practice/enchanting_practice.tscn"
const VILLAGE_SCENE := "res://village/village.tscn"
const TOWN_SCENE := "res://town/town.tscn"
const PICTURES: Dictionary[InterfacePreferences.Title, TitlePicture] = {
	InterfacePreferences.Title.STALL: preload("res://art/title/pictures/stall.tres"),
	InterfacePreferences.Title.BENCH: preload("res://art/title/pictures/bench.tres"),
	InterfacePreferences.Title.TOWN: preload("res://art/title/pictures/town.tres"),
	InterfacePreferences.Title.ROAD: preload("res://art/title/pictures/road.tres"),
}
const BUTTON_HEIGHT := 50.0
## Between the menu and the edge of the screen
const EDGE := 12.0

var _backdrop := TitleBackdrop.new()
var _menu := VBoxContainer.new()
var _continue_button: Button
var _save_label: Label
var _settings_button: Button
var _status_label: Label
var _confirm_new: ConfirmationDialog


func _ready() -> void:
	theme = CandlelitStyles.THEME
	Settings.register_theme(theme)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_build_ui()
	refresh()
	resized.connect(_lay_out)
	_menu.minimum_size_changed.connect(_lay_out)
	Settings.interface.changed.connect(_show_picture)
	_show_picture()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key.pressed and not key.echo and key.keycode == KEY_F2:
		get_viewport().set_input_as_handled()
		Settings.interface.cycle_title(-1 if key.shift_pressed else 1)


## Shows or hides Continue and Settings for what exists now
func refresh() -> void:
	var game := SaveManager.read_save()
	_continue_button.visible = game != null
	_save_label.visible = game != null
	_save_label.text = game.summary() if game else ""
	_settings_button.visible = SettingsOverlay.is_available()
	if game == null and SaveManager.has_save():
		_status_label.text = "The saved run is from another version and can't be continued."
	elif SaveManager.used_older_copy:
		_status_label.text = "The last save was damaged, so this is the one before it."
	else:
		_status_label.text = ""


func _on_continue() -> void:
	if not SaveManager.continue_game():
		refresh()


func _on_new_game() -> void:
	if SaveManager.has_save():
		_confirm_new.popup_centered()
	else:
		SaveManager.start_new_game()


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_backdrop)
	_menu.add_theme_constant_override("separation", 8)
	add_child(_menu)
	_continue_button = _button(_menu, "Continue", _on_continue)
	_save_label = Label.new()
	_save_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_menu.add_child(_save_label)
	_button(_menu, "New game", _on_new_game)
	_button(_menu, "The village", get_tree().change_scene_to_file.bind(VILLAGE_SCENE))
	_button(_menu, "Town map prototype", get_tree().change_scene_to_file.bind(TOWN_SCENE))
	_button(_menu, "Your town runs", func() -> void: add_child(RunsMenu.new(TownSlots.new())))
	_button(_menu, "Enchanting practice", get_tree().change_scene_to_file.bind(PRACTICE_SCENE))
	_button(_menu, "Lab", get_tree().change_scene_to_file.bind(LAB_SCENE))
	_settings_button = _button(_menu, "Settings", func() -> void: SettingsOverlay.open(self))
	_button(_menu, "Quit", get_tree().quit)
	_status_label = Label.new()
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_menu.add_child(_status_label)

	_confirm_new = ConfirmationDialog.new()
	_confirm_new.title = "Start a new game?"
	_confirm_new.dialog_text = "This replaces your saved run."
	_confirm_new.ok_button_text = "Start a new game"
	_confirm_new.confirmed.connect(SaveManager.start_new_game)
	add_child(_confirm_new)


func _button(parent: Control, label: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = label
	b.custom_minimum_size.y = BUTTON_HEIGHT
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	parent.add_child(b)
	return b


func _show_picture() -> void:
	_backdrop.picture = PICTURES[Settings.interface.title]
	_menu.theme = _backdrop.picture.menu_theme
	_lay_out()


## Keeps the menu in the calm part of the picture, and on the screen however long it is
func _lay_out() -> void:
	var area := _backdrop.menu_area()
	_menu.size = Vector2(area.size.x, 0.0)
	var at := area.get_center() - _menu.size / 2.0
	var most := (size - _menu.size - Vector2.ONE * EDGE).max(Vector2.ONE * EDGE)
	_menu.position = at.clamp(Vector2.ONE * EDGE, most)
