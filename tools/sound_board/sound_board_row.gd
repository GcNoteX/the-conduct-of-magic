class_name SoundBoardRow
extends HBoxContainer

## One sound on the sound board: buttons to hear it, sliders to change it, and a way to keep or
## undo the changes. The sound is a SoundEffect, or an AmbienceLayer, which plays until it's
## clicked again.

signal changed
signal played

## Which settings have a slider: what it's called, and its lowest, highest and smallest step
const DIALS: Dictionary[StringName, Array] = {
	&"volume_db": ["Loudness", -50.0, 0.0, 0.5, "%.1f dB"],
	&"volume_variation_db": ["Loudness varies", 0.0, 6.0, 0.5, "± %.1f dB"],
	&"pitch_variation": ["Pitch varies", 0.0, 3.0, 0.1, "± %.1f"],
}
const PREVIEW_FADE := 0.5

var sound: Resource

## The settings as they were last saved
var _saved: Dictionary[StringName, float] = {}
var _sliders: Dictionary[StringName, HSlider] = {}
var _values: Dictionary[StringName, Label] = {}
var _save_button: Button
var _undo_button: Button
var _play_button: Button
## Only for the sounds of places
var _voice: FadingPlayer


func _init(new_sound: Resource) -> void:
	sound = new_sound
	for dial in DIALS:
		if dial in sound:
			_saved[dial] = sound.get(dial)


func _ready() -> void:
	add_theme_constant_override("separation", 16)
	_play_button = CandlelitStyles.add_button(self, _title(), play)
	_play_button.custom_minimum_size.x = SoundBoard.TITLE_WIDTH
	_play_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_play_button.toggle_mode = sound is AmbienceLayer
	var takes := HFlowContainer.new()
	takes.add_theme_constant_override("h_separation", 4)
	takes.add_theme_constant_override("v_separation", 4)
	takes.custom_minimum_size.x = SoundBoard.TAKES_WIDTH
	takes.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(takes)
	if sound is SoundEffect:
		_add_takes(takes)
	for dial in _saved:
		_add_dial(dial)
	_undo_button = CandlelitStyles.add_button(self, "Undo", undo)
	_save_button = CandlelitStyles.add_button(self, "Save", save)
	_refresh()


func _exit_tree() -> void:
	if _voice != null:
		SoundPlayer.take_back(_voice)
		_voice = null


## Saving needs the project's own files, which only a game started from the editor has
static func can_save() -> bool:
	return OS.has_feature("editor")


func play(take: int = SoundPlayer.ANY_TAKE) -> void:
	if sound is SoundEffect:
		SoundPlayer.play(sound, take)
		played.emit()
		return
	var layer: AmbienceLayer = sound
	if _voice == null:
		_voice = SoundPlayer.lend_voice(AudioBuses.AMBIENCE)
		_voice.stream = layer.stream
	_voice.full_db = layer.volume_db
	if not _voice.playing:
		_voice.play()
	_voice.fade_to(1.0 if _play_button.button_pressed else 0.0, PREVIEW_FADE)


func is_changed() -> bool:
	return _saved.keys().any(
		func(d: StringName) -> bool: return not is_equal_approx(sound.get(d), _saved[d])
	)


func save() -> void:
	if not is_changed() or not can_save():
		return
	var err := ResourceSaver.save(sound, sound.resource_path)
	if err != OK:
		push_warning("Couldn't save %s: %s" % [sound.resource_path, error_string(err)])
		return
	for dial in _saved:
		_saved[dial] = sound.get(dial)
	_refresh()
	changed.emit()


func undo() -> void:
	for dial in _saved:
		_sliders[dial].value = _saved[dial]


func _on_dialled(value: float, dial: StringName) -> void:
	sound.set(dial, value)
	if _voice != null and dial == &"volume_db":
		_voice.full_db = value
	_refresh()
	changed.emit()


func _refresh() -> void:
	for dial in _saved:
		_values[dial].text = DIALS[dial][4] % sound.get(dial)
	_undo_button.disabled = not is_changed()
	_save_button.disabled = not is_changed() or not can_save()


func _title() -> String:
	return sound.resource_path.get_file().get_basename().replace("_", " ").capitalize()


func _add_takes(parent: Node) -> void:
	var effect: SoundEffect = sound
	if effect.takes.size() < 2:
		return
	for i in mini(effect.takes.size(), SoundBoard.MOST_TAKE_BUTTONS):
		var button := CandlelitStyles.add_button(parent, str(i + 1), play.bind(i))
		button.add_theme_font_size_override("font_size", 16)
		button.custom_minimum_size.x = 36


func _add_dial(dial: StringName) -> void:
	var about: Array = DIALS[dial]
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.custom_minimum_size.x = SoundBoard.DIAL_WIDTH
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(box)
	var words := HBoxContainer.new()
	box.add_child(words)
	var title := CandlelitStyles.add_label(words, about[0], CandlelitStyles.SOFT_LABEL)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_values[dial] = CandlelitStyles.add_label(words, "", CandlelitStyles.SOFT_LABEL)
	var slider := HSlider.new()
	slider.min_value = about[1]
	slider.max_value = about[2]
	slider.step = about[3]
	slider.value = sound.get(dial)
	slider.focus_mode = Control.FOCUS_NONE
	# The wheel is for going through the list
	slider.scrollable = false
	slider.value_changed.connect(_on_dialled.bind(dial))
	slider.drag_ended.connect(_on_let_go)
	box.add_child(slider)
	_sliders[dial] = slider


## Letting go of a slider plays the sound, to hear what changed
func _on_let_go(has_changed: bool) -> void:
	if has_changed and sound is SoundEffect:
		play()
