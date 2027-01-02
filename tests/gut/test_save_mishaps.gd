extends GutTest

## Saving, menus and music when something happens at just the wrong moment

const TOWN := preload("res://town/content/town.tres")
const SCENE := preload("res://town/town.tscn")
const DAY := preload("res://day/day.tscn")
const FOLDER := "user://test_save_mishaps"
const HAND := TownSlot.Kind.HAND
const AUTO := TownSlot.Kind.AUTO

var _slots: TownSlots


## A run that can't be written
class FullDisk:
	extends TownSlot

	func write(_file: TownSaveFile, _kind: TownSlot.Kind) -> Error:
		return ERR_FILE_CANT_WRITE


func before_each() -> void:
	_clear()
	DirAccess.make_dir_recursive_absolute(FOLDER)
	_slots = TownSlots.new(FOLDER, "")


func after_each() -> void:
	get_tree().paused = false
	if Settings.is_menu_open():
		Settings.close_menu()
	TownKeeper.forget_next()
	_clear()


func test_a_copy_does_not_take_the_place_of_a_new_run() -> void:
	var slot := _write(500, HAND)
	TownKeeper.start_new_next()
	var screen := _open_town()
	_menu(screen)._on_copy_wanted(_slots.find(slot.id))
	screen.session.run.gold = 7
	screen._keeper.save(AUTO)
	assert_eq(_slots.all().size(), 3, "the run, its copy and the new one")


func test_a_copy_of_the_run_being_played_is_up_to_date() -> void:
	var slot := _write(10, AUTO)
	var screen := _open_town()
	screen.session.run.gold = 777
	_menu(screen)._on_copy_wanted(_slots.find(slot.id))
	assert_eq(_slots.all().size(), 2)
	for other in _slots.all():
		assert_eq(other.newest().gold(), 777)


func test_a_run_that_could_not_be_opened_is_not_opened_later() -> void:
	var old := _write(500, HAND)
	_write(900, AUTO)
	var screen := _open_town()
	screen.session.run.gold = 950
	var slot := screen._keeper.slot
	screen._keeper.slot = FullDisk.new()
	_menu(screen)._on_open_wanted(_slots.find(old.id).files[HAND], _slots.find(old.id))
	screen._keeper.slot = slot
	screen.session.run.gold = 1000
	assert_eq(screen._keeper.save(AUTO), OK)
	screen.free()
	assert_eq(_open_town().session.run.gold, 1000)


func test_an_autosave_that_failed_is_tried_again_soon() -> void:
	TownKeeper.start_new_next()
	var keeper := _open_town()._keeper
	keeper.session.run.gold = 61
	var slot := keeper.slot
	keeper.slot = FullDisk.new()
	keeper.ask_to_save()
	keeper._process(TownKeeper.SOONEST + 1.0)
	keeper.slot = slot
	keeper._process(TownKeeper.SOONEST + 1.0)
	assert_eq(_slots.all().size(), 1)


func test_the_newest_save_outlives_a_second_mishap() -> void:
	var path := FOLDER + "/x/run.txt"
	var good := func(at: String) -> bool: return FileAccess.get_file_as_string(at).ends_with("end")
	for text: String in ["1 end", "2 end", "3 end"]:
		SaveStore.write_text(path, text, good)
	# The game stopped while the third one was getting its name
	DirAccess.rename_absolute(path, SaveStore.beside(path, SaveStore.NEW))
	var fail := func(_at: String) -> Error: return ERR_FILE_CANT_WRITE
	SaveStore.write(path, fail, good)
	assert_eq(FileAccess.get_file_as_string(SaveStore.newest_good(path, good)), "3 end")


func test_escape_closes_the_settings_before_the_menu_behind() -> void:
	var day: Day = DAY.instantiate()
	add_child_autofree(day)
	await wait_process_frames(2)
	await _press(KEY_ESCAPE)
	assert_true(day._pause_menu.is_open())
	await _press(KEY_F10)
	assert_true(Settings.is_menu_open())
	await _press(KEY_ESCAPE)
	assert_true(day._pause_menu.is_open())
	assert_false(Settings.is_menu_open())
	await _press(KEY_ESCAPE)
	assert_false(get_tree().paused, "nothing is open, so nothing is paused")


func test_leaving_the_music_leaves_nothing_behind() -> void:
	var playlist := MusicPlaylist.new()
	playlist.tracks = [load("res://audio/music/exploration.tres")]
	add_child(playlist)
	playlist.set_on(true)
	playlist.free()
	assert_eq(SoundPlayer.song_shift, 0)


func _open_town() -> TownScreen:
	var out: TownScreen = SCENE.instantiate()
	out.slots = _slots
	add_child_autofree(out)
	out._keeper.quit = func() -> void: pass
	return out


func _menu(screen: TownScreen) -> RunsMenu:
	var out := RunsMenu.new(_slots, screen._keeper)
	add_child_autofree(out)
	return out


func _write(gold: int, kind: TownSlot.Kind) -> TownSlot:
	var out := _slots.make_new()
	var run := TownSession.new(TOWN, null, 1).run
	run.gold = gold
	out.write(TownSaveFile.for_run(run), kind)
	return out


func _press(key: Key) -> void:
	for is_down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = key
		event.physical_keycode = key
		event.pressed = is_down
		get_viewport().push_input(event)
	await wait_process_frames(3)


func _clear() -> void:
	for folder in DirAccess.get_directories_at(FOLDER):
		for file in DirAccess.get_files_at(FOLDER.path_join(folder)):
			DirAccess.remove_absolute(FOLDER.path_join(folder).path_join(file))
		DirAccess.remove_absolute(FOLDER.path_join(folder))
