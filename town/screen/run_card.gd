class_name RunCard
extends PanelContainer

## One run in the list of runs: a picture of where it is, its name, and its saves to open

signal wants_to_open(file: TownSaveFile)
signal wants_copy
signal wants_removal
signal wants_to_save

const PICTURE_SIZE := Vector2(300, 190)
const HAND_LINE := "Saved by you"
const AUTO_LINE := "Autosave"
## Most of the replaced saves to show
const MOST_EARLIER := 8
const PLAYING := "You’re playing this one"

var slot: TownSlot

var _town: TownDefinition
## Whether this is the run being played now
var _is_current: bool
var _name_row: HBoxContainer
var _saves: VBoxContainer
var _shows_earlier := false


func _init(town: TownDefinition, new_slot: TownSlot, is_current: bool) -> void:
	_town = town
	slot = new_slot
	_is_current = is_current


func _ready() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	add_child(row)
	var picture := SavePicture.new(_town, slot.newest())
	picture.custom_minimum_size = PICTURE_SIZE
	picture.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(picture)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 8)
	row.add_child(box)
	_name_row = HBoxContainer.new()
	_name_row.custom_minimum_size.y = 46
	box.add_child(_name_row)
	_saves = VBoxContainer.new()
	box.add_child(_saves)
	_build_name()
	_build_saves()


static func describe(file: TownSaveFile) -> String:
	return (
		"Day %d, %s · %s gold · played %s"
		% [
			file.day(),
			TownClock.clock_text(file.minutes()),
			CandlelitStyles.number(file.gold()),
			played_text(file.seconds_played())
		]
	)


static func played_text(seconds: float) -> String:
	var whole := floori(seconds / 60.0)
	if whole < 60:
		return "%d min" % whole
	return "%d h %02d min" % [whole / 60, whole % 60]


## When something was saved, in the player's own time
static func when_text(saved_at: float) -> String:
	var bias: int = Time.get_time_zone_from_system().bias * 60
	var here := int(saved_at) + bias
	var now := int(Time.get_unix_time_from_system()) + bias
	var at := Time.get_datetime_dict_from_unix_time(here)
	var clock := "%d:%02d" % [at.hour, at.minute]
	var days_ago := floori(now / 86400.0) - floori(here / 86400.0)
	if days_ago == 0:
		return "today at %s" % clock
	if days_ago == 1:
		return "yesterday at %s" % clock
	return "%04d-%02d-%02d at %s" % [at.year, at.month, at.day, clock]


func _build_name() -> void:
	CandlelitStyles.clear(_name_row)
	var title := CandlelitStyles.add_label(_name_row, slot.name, CandlelitStyles.HEADING_LABEL)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.tooltip_text = slot.name
	title.mouse_filter = Control.MOUSE_FILTER_PASS
	if _is_current:
		CandlelitStyles.add_button(
			_name_row, "Save now", wants_to_save.emit, CandlelitStyles.GOLD_BUTTON
		)
	CandlelitStyles.add_button(_name_row, "Rename", _start_renaming)
	CandlelitStyles.add_button(_name_row, "Copy", wants_copy.emit)
	if not _is_current:
		CandlelitStyles.add_button(_name_row, "Delete", _ask_to_delete)


func _start_renaming() -> void:
	CandlelitStyles.clear(_name_row)
	var edit := LineEdit.new()
	edit.text = slot.name
	edit.max_length = TownSlot.LONGEST_NAME
	edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_row.add_child(edit)
	var keep := func() -> void:
		slot.rename(edit.text)
		_build_name()
	edit.text_submitted.connect(keep.unbind(1))
	edit.gui_input.connect(_on_name_input)
	CandlelitStyles.add_button(_name_row, "Keep this name", keep, CandlelitStyles.GOLD_BUTTON)
	CandlelitStyles.add_button(_name_row, "Cancel", _build_name)
	edit.grab_focus()
	edit.select_all()


## Esc leaves the old name, rather than closing the whole list
func _on_name_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_build_name()


func _ask_to_delete() -> void:
	CandlelitStyles.clear(_name_row)
	var question := CandlelitStyles.add_label(
		_name_row, "Delete “%s” and all its saves?" % slot.name
	)
	question.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	question.tooltip_text = slot.name
	question.mouse_filter = Control.MOUSE_FILTER_PASS
	question.add_theme_color_override("font_color", CandlelitStyles.WARNING)
	question.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	CandlelitStyles.add_button(_name_row, "Yes, delete it", wants_removal.emit)
	CandlelitStyles.add_button(_name_row, "Keep it", _build_name, CandlelitStyles.GOLD_BUTTON)


func _build_saves() -> void:
	CandlelitStyles.clear(_saves)
	if _is_current:
		CandlelitStyles.add_label(_saves, PLAYING, CandlelitStyles.SOFT_LABEL)
	var newest := slot.newest()
	for kind: TownSlot.Kind in slot.files:
		var file: TownSaveFile = slot.files[kind]
		_add_save(file, file == newest)
	if slot.is_recovered:
		CandlelitStyles.add_text(_saves, TownKeeper.WAS_DAMAGED, CandlelitStyles.SOFT_LABEL)
	var earlier := slot.earlier().slice(0, MOST_EARLIER)
	if earlier.is_empty():
		return
	var toggle := CandlelitStyles.add_button(
		_saves,
		"Hide earlier saves" if _shows_earlier else "Earlier saves (%d)" % earlier.size(),
		_toggle_earlier
	)
	toggle.flat = true
	toggle.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	if _shows_earlier:
		for file in earlier:
			_add_save(file, false)


func _toggle_earlier() -> void:
	_shows_earlier = not _shows_earlier
	_build_saves()


func _add_save(file: TownSaveFile, is_newest: bool) -> void:
	var row := HBoxContainer.new()
	_saves.add_child(row)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	CandlelitStyles.add_label(words, describe(file))
	var line := (
		"%s, %s" % [AUTO_LINE if slot.is_auto(file) else HAND_LINE, when_text(file.saved_at)]
	)
	CandlelitStyles.add_label(words, line, CandlelitStyles.SOFT_LABEL)
	var variation := CandlelitStyles.GOLD_BUTTON if is_newest and not _is_current else &""
	var open := CandlelitStyles.add_button(row, "Open", wants_to_open.emit.bind(file), variation)
	open.custom_minimum_size.x = 130
	open.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if not file.can_be_opened():
		open.disabled = true
		open.tooltip_text = TownSaveFile.TOO_NEW
