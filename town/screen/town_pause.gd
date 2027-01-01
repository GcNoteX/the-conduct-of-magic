class_name TownPause
extends Node

## Esc in the town: a pause menu to save, see all runs, change settings or leave

const SAVED := "Saved."
const RUNS := "All runs"
const MAIN_MENU_SCENE := "res://menus/main_menu.tscn"

var _keeper: TownKeeper
var _menu: PauseMenu


func _init(keeper: TownKeeper) -> void:
	_keeper = keeper


func _ready() -> void:
	_menu = PauseMenu.new()
	add_child(_menu)
	_menu.theme = CandlelitStyles.THEME
	if _keeper.is_on:
		_menu.add_choice(RUNS, show_runs)
	_menu.save_requested.connect(_on_save_wanted)
	_menu.quit_to_main_menu_requested.connect(_on_leave_wanted.bind(false))
	_menu.quit_game_requested.connect(_on_leave_wanted.bind(true))


func _unhandled_input(event: InputEvent) -> void:
	# Halfway through a drag the button would come up unseen while paused
	var is_dragging := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if event.is_action_pressed(PauseMenu.PAUSE_ACTION) and not _menu.is_open() and not is_dragging:
		_menu.open()
		get_viewport().set_input_as_handled()


func show_runs() -> void:
	var runs := RunsMenu.new(_keeper.slots, _keeper)
	_menu.add_child(runs)


func _on_save_wanted() -> void:
	var err := _keeper.save(TownSlot.Kind.HAND)
	_menu.show_status(SAVED if err == OK else TownKeeper.FAILED)


func _on_leave_wanted(to_desktop: bool) -> void:
	if _keeper.save(TownSlot.Kind.AUTO) != OK:
		_menu.show_status(TownKeeper.FAILED)
	elif to_desktop:
		get_tree().quit()
	else:
		get_tree().paused = false
		get_tree().change_scene_to_file(MAIN_MENU_SCENE)
