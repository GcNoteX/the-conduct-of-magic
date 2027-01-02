extends GutTest

## SaveStore never loses a good save: not when writing fails part way, when the game stops in the
## middle, or when a file is damaged later. And it refuses .tres saves that carry code.

const FOLDER := "user://test_save_store"
const PATH := FOLDER + "/run.txt"
const SHOP_PATH := FOLDER + "/shop.tres"
const END := "end"


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	_clear()


func after_all() -> void:
	_clear()
	DirAccess.remove_absolute(FOLDER)


func test_a_save_is_written_and_replaced() -> void:
	for text: String in ["one end", "two end"]:
		assert_eq(SaveStore.write_text(PATH, text, _is_good), OK)
		assert_eq(_newest(), text)
	assert_eq(_names(), ["run.old1.txt", "run.txt"])


func test_only_so_many_older_saves_are_kept() -> void:
	for i in 6:
		SaveStore.write_text(PATH, "%d end" % i, _is_good, 2)
	assert_eq(_names(), ["run.old1.txt", "run.old2.txt", "run.txt"])
	assert_eq(_text(SaveStore.older(PATH)[0]), "4 end")
	assert_eq(_text(SaveStore.older(PATH)[1]), "3 end")


func test_a_failed_write_leaves_the_save_alone() -> void:
	SaveStore.write_text(PATH, "good end", _is_good)
	var disk_full := func(at: String) -> Error:
		_put(at, "half a sa")
		return ERR_FILE_CANT_WRITE
	assert_eq(SaveStore.write(PATH, disk_full, _is_good), ERR_FILE_CANT_WRITE)
	var unnoticed := func(at: String) -> Error:
		_put(at, "half a sa")
		return OK
	assert_eq(SaveStore.write(PATH, unnoticed, _is_good), ERR_FILE_CORRUPT)
	assert_eq(_newest(), "good end")
	assert_eq(_names(), ["run.txt"], "and nothing is left lying around")


func test_a_folder_that_cannot_be_written_to() -> void:
	_put(PATH, "good end")
	assert_ne(SaveStore.write_text(PATH + "/inside/run.txt", "x end", _is_good), OK)
	assert_engine_error_count(1, "the engine says so too")
	assert_eq(_newest(), "good end")


func test_stopping_in_the_middle_of_a_write() -> void:
	# Stopped while writing: the new file is only half there
	_put(PATH, "before end")
	_put(SaveStore.beside(PATH, SaveStore.NEW), "after, but ha")
	assert_eq(_newest(), "before end")
	# Stopped between moving the old save away and moving the new one in
	DirAccess.rename_absolute(PATH, SaveStore.beside(PATH, "old1"))
	_put(SaveStore.beside(PATH, SaveStore.NEW), "after end")
	assert_true(SaveStore.exists(PATH))
	assert_eq(_newest(), "after end")
	SaveStore.write_text(PATH, "later end", _is_good)
	assert_eq(_names(), ["run.old1.txt", "run.old2.txt", "run.txt"])
	assert_eq(FileAccess.get_file_as_string(SaveStore.beside(PATH, "old1")), "after end")


func test_a_damaged_save_is_set_aside() -> void:
	SaveStore.write_text(PATH, "one end", _is_good)
	SaveStore.write_text(PATH, "two end", _is_good)
	_put(PATH, "")
	assert_eq(_newest(), "one end")
	SaveStore.write_text(PATH, "three end", _is_good)
	assert_eq(_newest(), "three end")
	assert_eq(_names(), ["run.broken.txt", "run.old1.txt", "run.txt"])
	_put(PATH, "x")
	_put(SaveStore.beside(PATH, "old1"), "x")
	assert_eq(SaveStore.newest_good(PATH, _is_good), "")
	SaveStore.remove(PATH)
	assert_eq(_names(), [])


func test_plain_saves_are_told_from_code() -> void:
	var head := '[gd_resource type="Resource" script_class="TownRun" format=3]\n'
	for version: String in ["1", "2"]:
		var path := "res://tests/fixtures/town_saves/version_%s.tres" % version
		assert_true(SaveStore.is_plain(FileAccess.get_file_as_string(path)))
	for bad: String in [
		'[sub_resource type="GDScript" id="1"]',
		'[sub_resource  type = "GDScript" id="1"]',
		'[sub_resource type="CSharpScript" id="1"]',
		'[sub_resource type="Animation" id="1"]',
		'[sub_resource\ntype="Resource" id="1"]',
		'[ext_resource type="Script" path="user://x.gd" id="1"]',
		'[ext_resource type="Script" path = "/tmp/x.gd" id="1"]',
		'[ext_resource type="Script" path="C:/x.gd" id="1"]',
		'[ext_resource type="Script" path="res://../x.gd" id="1"]',
		'[ext_resource type="Script" id="1"\npath="user://x.gd"]',
		'[resource]\nbag = Resource("user://x.tres")',
		'[resource]\nbag = Object(Node,"script":null)',
	]:
		assert_false(SaveStore.is_plain(head + bad), bad)


func test_the_shop_game_gets_its_older_save_back() -> void:
	var game := SaveGame.new()
	game.player = Player.new()
	game.day_number = 4
	assert_eq(SaveManager.write_save(game, SHOP_PATH), OK)
	game.day_number = 5
	assert_eq(SaveManager.write_save(game, SHOP_PATH), OK)
	assert_eq(SaveManager.read_save(SHOP_PATH).day_number, 5)
	assert_false(SaveManager.used_older_copy)
	var text := _text(SHOP_PATH)
	_put(SHOP_PATH, text.left(text.length() / 2))
	assert_eq(SaveManager.read_save(SHOP_PATH).day_number, 4)
	assert_true(SaveManager.used_older_copy)
	SaveManager.delete_save(SHOP_PATH)
	assert_false(SaveManager.has_save(SHOP_PATH))


func _is_good(path: String) -> bool:
	return _text(path).ends_with(END)


func _newest() -> String:
	return _text(SaveStore.newest_good(PATH, _is_good))


func _names() -> Array:
	var out := Array(DirAccess.get_files_at(FOLDER))
	out.sort()
	return out


func _text(path: String) -> String:
	return FileAccess.get_file_as_string(path)


func _put(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _clear() -> void:
	for file in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(FOLDER.path_join(file))
