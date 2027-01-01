extends GutTest

## The sound board: changes are heard at once, can be undone, and are kept in the sound's .tres

const COPY := "user://test_sound_board_effect.tres"

## In a variable: GDScript works out a property of a constant once, when it reads the script
var _coins: SoundEffect = Sounds.COINS_EARNED
var _before: Dictionary[StringName, float] = {}


func before_each() -> void:
	for dial: StringName in SoundBoardRow.DIALS:
		_before[dial] = _coins.get(dial)


func after_each() -> void:
	for dial in _before:
		_coins.set(dial, _before[dial])
	get_tree().paused = false


func test_every_sound_is_on_the_board() -> void:
	var listed: Array[Resource] = []
	for group: Array in SoundBoard.all_sounds().values():
		listed.append_array(group)
	var effects := Array(ResourceLoader.list_directory(SoundBoard.EFFECTS)).filter(
		func(f: String) -> bool: return f.ends_with(".tres")
	)
	assert_eq(listed.filter(func(s: Resource) -> bool: return s is SoundEffect).size(), 33)
	assert_eq(effects.size(), 33)
	assert_has(listed, _coins, "the same one the game plays")


func test_a_slider_changes_the_sound_the_game_uses_and_undo_brings_it_back() -> void:
	var row := _row(_coins)
	watch_signals(row)
	assert_false(row.is_changed())
	row._sliders[&"volume_db"].value = _before[&"volume_db"] - 5.0
	assert_almost_eq(_coins.volume_db, _before[&"volume_db"] - 5.0, 0.01)
	assert_true(row.is_changed())
	assert_signal_emitted(row, "changed")
	row.undo()
	assert_almost_eq(_coins.volume_db, _before[&"volume_db"], 0.01)
	assert_false(row.is_changed())


func test_saving_writes_the_file() -> void:
	var effect: SoundEffect = _coins.duplicate()
	assert_eq(ResourceSaver.save(effect, COPY), OK)
	effect.take_over_path(COPY)
	var row := _row(effect)
	row._sliders[&"volume_db"].value = -33.0
	row._sliders[&"pitch_variation"].value = 1.2
	row.save()
	assert_false(row.is_changed())
	var loaded: SoundEffect = ResourceLoader.load(COPY, "", ResourceLoader.CACHE_MODE_IGNORE)
	assert_almost_eq(loaded.volume_db, -33.0, 0.01)
	assert_almost_eq(loaded.pitch_variation, 1.2, 0.01)
	assert_eq(loaded.takes.size(), _coins.takes.size(), "the rest is kept")
	assert_eq(loaded.bus, _coins.bus)
	DirAccess.remove_absolute(COPY)


func test_the_key_pauses_the_game_and_lets_it_go_on() -> void:
	var key := SoundBoardKey.new()
	add_child_autofree(key)
	key.open()
	assert_true(get_tree().paused)
	await wait_process_frames(2)
	key.close()
	assert_false(get_tree().paused)


func test_the_key_leaves_a_game_paused_that_was_paused() -> void:
	var key := SoundBoardKey.new()
	add_child_autofree(key)
	get_tree().paused = true
	key.open()
	key.close()
	assert_true(get_tree().paused)


func _row(sound: Resource) -> SoundBoardRow:
	var row := SoundBoardRow.new(sound)
	add_child_autofree(row)
	return row


func test_esc_closes_only_the_board_over_a_pause_menu() -> void:
	var key := SoundBoardKey.new()
	add_child_autofree(key)
	var menu := PauseMenu.new()
	add_child_autofree(menu)
	menu.open()
	key.open()
	var esc := InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	get_viewport().push_input(esc)
	assert_null(key._layer, "the board went away")
	assert_true(menu.is_open(), "the menu behind it is still there")
	assert_true(get_tree().paused)
	menu.close()
	assert_false(get_tree().paused)
