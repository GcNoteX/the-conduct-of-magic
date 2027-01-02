class_name RunsMenu
extends Control

## The list of the player's town runs, opened from the main menu and from the pause menu in town:
## open a save, save now, copy, rename and delete. Opening one goes to the town.

signal closed

const TOWN := "res://town/content/town.tres"
const WIDTH := 1240.0
const MARGIN := 48
const EMPTY := "You have no town runs yet."
const DAMAGED := "%d of your saves can’t be read. The files are still there, in %s."
const COPY_FAILED := "Couldn’t make a copy."
const NOT_SAVED := "Couldn’t save, so the run you’re in is still open."

## The run being played, or null on the main menu
var keeper: TownKeeper
var slots: TownSlots

## Loaded when the list is first shown, since the main menu has no other use for it
var _town: TownDefinition
var _list: VBoxContainer
var _status: Label


func _init(new_slots: TownSlots, new_keeper: TownKeeper = null) -> void:
	slots = new_slots
	keeper = new_keeper


func _ready() -> void:
	theme = CandlelitStyles.THEME
	Settings.register_theme(theme)
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_town = load(TOWN)
	_build_ui()
	refresh()


func _unhandled_input(event: InputEvent) -> void:
	if not Settings.is_menu_open() and event.is_action_pressed(PauseMenu.PAUSE_ACTION):
		close()
		get_viewport().set_input_as_handled()


func close() -> void:
	closed.emit()
	queue_free()


func refresh() -> void:
	CandlelitStyles.clear(_list)
	var runs := slots.all()
	for slot in runs:
		var card := RunCard.new(_town, slot, keeper != null and keeper.slot.id == slot.id)
		card.wants_to_open.connect(_on_open_wanted.bind(slot))
		card.wants_copy.connect(_on_copy_wanted.bind(slot))
		card.wants_removal.connect(_on_removal_wanted.bind(slot))
		card.wants_to_save.connect(_on_save_wanted)
		_list.add_child(card)
	if runs.is_empty():
		CandlelitStyles.add_label(_list, EMPTY, CandlelitStyles.SOFT_LABEL)
	var broken := slots.count_broken()
	_say(DAMAGED % [broken, ProjectSettings.globalize_path(slots.folder)] if broken > 0 else "")


## Goes to the town, which opens what TownKeeper was told to open next. The run being played is
## saved first; if that fails, nothing happens.
func go() -> void:
	if keeper != null and keeper.save(TownSlot.Kind.AUTO) != OK:
		TownKeeper.forget_next()
		_say(NOT_SAVED)
		return
	get_tree().paused = false
	get_tree().change_scene_to_file(TownKeeper.TOWN_SCENE)


func _on_open_wanted(file: TownSaveFile, slot: TownSlot) -> void:
	TownKeeper.open_next(slot, file)
	go()


func _on_new_wanted() -> void:
	TownKeeper.start_new_next()
	go()


func _on_copy_wanted(slot: TownSlot) -> void:
	if keeper != null and keeper.is_on:
		# A new run that isn't saved yet has only its number, which the copy would take
		DirAccess.make_dir_recursive_absolute(keeper.slot.folder)
		if keeper.slot.id == slot.id and keeper.save(TownSlot.Kind.AUTO) != OK:
			_say(COPY_FAILED)
			return
	var copy := slots.copy(slots.find(slot.id))
	refresh()
	if copy == null:
		_say(COPY_FAILED)


func _on_removal_wanted(slot: TownSlot) -> void:
	slots.remove(slot)
	refresh()


func _on_save_wanted() -> void:
	var err := keeper.save(TownSlot.Kind.HAND)
	refresh()
	_say("Saved." if err == OK else TownKeeper.FAILED)


func _say(text: String) -> void:
	_status.text = text
	_status.visible = not text.is_empty()


func _build_ui() -> void:
	var back := ColorRect.new()
	back.color = Color(CandlelitStyles.NIGHT, 0.94)
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, MARGIN)
	add_child(margin)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = WIDTH
	column.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_theme_constant_override("separation", 16)
	margin.add_child(column)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	column.add_child(top)
	var title := CandlelitStyles.add_label(top, "Your town runs", CandlelitStyles.TITLE_LABEL)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	CandlelitStyles.add_button(top, "Start a new run", _on_new_wanted)
	CandlelitStyles.add_button(top, "Back", close, CandlelitStyles.LEAVE_BUTTON)
	_status = CandlelitStyles.add_text(column, "")
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 16)
	scroll.add_child(_list)
	if OS.is_debug_build():
		column.add_child(TestStartsBox.new(slots, keeper, _town, go))
