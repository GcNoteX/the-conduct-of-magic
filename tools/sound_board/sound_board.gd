class_name SoundBoard
extends Control

## Every sound in the game in one list, to hear them and set them by ear. Changes are heard at
## once, also in a game that is paused behind it, and Save writes them to the sound's .tres.
## Open it with F6 from the editor, or with F9 at any moment while playing a debug build.

signal closed

const EFFECTS := "res://audio/effects/"
const PLACES := "res://town/content/ambience/"
const GROUPS: Dictionary[String, String] = {
	"Interface": "Buttons and panels", "SFX": "Things that happen", "Ambience": "Places"
}
const REPEAT_SECONDS := 0.45
const TITLE_WIDTH := 280.0
## Room for eight takes; more go on a second line
const TAKES_WIDTH := 384.0
const DIAL_WIDTH := 200.0
## Keeps the scroll bar off the last buttons
const SCROLL_BAR_ROOM := 24
## The most takes that get their own button; a scale has more
const MOST_TAKE_BUTTONS := 12

## Set when it lies over a game that has music of its own
var is_over_game := false

var _rows: Array[SoundBoardRow] = []
var _music: MusicPlaylist
var _save_all: Button
var _repeat: Button
var _last: SoundBoardRow
var _since_last := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	theme = CandlelitStyles.THEME
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_refresh()


func _process(delta: float) -> void:
	_since_last += delta
	if _repeat.button_pressed and _last != null and _since_last >= REPEAT_SECONDS:
		_since_last = 0.0
		_last.play()


## Before anything behind it hears of the key, such as a pause menu that would close unseen
func _input(event: InputEvent) -> void:
	if is_over_game and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		closed.emit()


## Every sound that can be set here, by the group it belongs to
static func all_sounds() -> Dictionary[String, Array]:
	var out: Dictionary[String, Array] = {}
	for group in GROUPS:
		out[group] = []
	for file in ResourceLoader.list_directory(EFFECTS):
		if file.ends_with(".tres"):
			var effect: SoundEffect = load(EFFECTS + file)
			out[effect.bus].append(effect)
	for file in ResourceLoader.list_directory(PLACES):
		if file.ends_with(".tres"):
			out["Ambience"].append(load(PLACES + file))
	return out


func save_all() -> void:
	for row in _rows:
		row.save()


func _refresh() -> void:
	var changed := _rows.filter(func(r: SoundBoardRow) -> bool: return r.is_changed()).size()
	_save_all.disabled = changed == 0 or not SoundBoardRow.can_save()
	_save_all.text = "Save all" if changed == 0 else "Save all (%d changed)" % changed


func _on_played(row: SoundBoardRow) -> void:
	_last = row
	_since_last = 0.0


func _build_ui() -> void:
	var back := ColorRect.new()
	back.color = CandlelitStyles.NIGHT
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 32)
	add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	margin.add_child(box)
	_build_top(box)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)
	var room := MarginContainer.new()
	room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room.add_theme_constant_override("margin_right", SCROLL_BAR_ROOM)
	scroll.add_child(room)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 6)
	room.add_child(list)
	var sounds := all_sounds()
	for group in GROUPS:
		CandlelitStyles.add_label(list, GROUPS[group], CandlelitStyles.HEADING_LABEL)
		for sound: Resource in sounds[group]:
			var row := SoundBoardRow.new(sound)
			list.add_child(row)
			row.changed.connect(_refresh)
			row.played.connect(_on_played.bind(row))
			_rows.append(row)


func _build_top(box: VBoxContainer) -> void:
	var top := HBoxContainer.new()
	box.add_child(top)
	var title := CandlelitStyles.add_label(top, "Sound board", CandlelitStyles.TITLE_LABEL)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_repeat = CandlelitStyles.add_button(top, "Repeat the last one", func() -> void: pass)
	_repeat.toggle_mode = true
	_repeat.tooltip_text = "Good for footsteps"
	if not is_over_game:
		_build_music(top)
	_save_all = CandlelitStyles.add_button(top, "", save_all, CandlelitStyles.GOLD_BUTTON)
	if is_over_game:
		CandlelitStyles.add_button(
			top, "Back to the game", closed.emit, CandlelitStyles.LEAVE_BUTTON
		)
	var help := "Click a name to hear it, or a number for one of its takes. "
	if SoundBoardRow.can_save():
		help += "Sliders work at once. Save keeps them."
	else:
		help += "Sliders work at once, but saving only works when started from the editor."
	CandlelitStyles.add_label(box, help, CandlelitStyles.SOFT_LABEL)


## Sounds have to be judged with the music under them, as loud as it is in the town
func _build_music(top: HBoxContainer) -> void:
	_music = MusicPlaylist.new()
	var folder := "res://audio/music/"
	for file in ResourceLoader.list_directory(folder):
		if file.ends_with(".tres"):
			_music.tracks.append(load(folder + file))
	add_child(_music)
	_music.set_on(true)
	CandlelitStyles.add_button(top, "Next song", _music.skip)
	var music := CandlelitStyles.add_button(
		top, "Music", func() -> void: _music.set_on(not _music.is_on())
	)
	music.toggle_mode = true
	music.set_pressed_no_signal(true)
