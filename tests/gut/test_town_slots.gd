extends GutTest

## The player's town runs on disk: saves by hand and autosaves, older copies, damaged files, and
## copying, renaming and deleting a run

const TOWN := preload("res://town/content/town.tres")
const FOLDER := "user://test_town_slots"
const HAND := TownSlot.Kind.HAND
const AUTO := TownSlot.Kind.AUTO

var slots: TownSlots


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	slots = TownSlots.new(FOLDER, "")
	_clear()


func after_all() -> void:
	_clear()
	DirAccess.remove_absolute(FOLDER)


func test_hand_saves_and_autosaves_are_apart() -> void:
	var slot := _saved_slot(50)
	_save(slot, 60, AUTO)
	slot = slots.find(slot.id)
	assert_eq(slot.files[HAND].gold(), 50)
	assert_eq(slot.files[AUTO].gold(), 60)
	assert_eq(slot.newest().gold(), 60)


func test_earlier_saves_can_still_be_opened() -> void:
	var slot := _saved_slot(1)
	for gold in range(2, 7):
		_save(slot, gold, AUTO)
	_save(slot, 7, HAND)
	slot = slots.find(slot.id)
	var golds := slot.earlier().map(func(f: TownSaveFile) -> int: return f.gold())
	assert_eq(golds, [5, 4, 3, 2, 1])


func test_a_damaged_save_falls_back_to_the_one_before() -> void:
	var slot := _saved_slot(1)
	_save(slot, 2, HAND)
	var path := slot.path_of(HAND)
	var whole := FileAccess.get_file_as_string(path)
	for broken: String in ["", "{", "\u0000\u0000\u0000", whole.left(whole.length() / 2)]:
		_write(path, broken)
		slot = slots.find(slot.id)
		assert_eq(slot.files[HAND].gold(), 1)
		assert_true(slot.is_recovered)
	_save(slot, 3, HAND)
	slot = slots.find(slot.id)
	assert_eq(slot.files[HAND].gold(), 3)
	assert_false(slot.is_recovered)
	assert_eq(slot.earlier()[0].gold(), 1, "the damaged file didn't push out the good one")


func test_copy_rename_and_delete() -> void:
	var slot := _saved_slot(50)
	slot.rename("  Bram’s apprentice  ")
	assert_eq(slots.find(slot.id).name, "Bram’s apprentice")
	var copy := slots.copy(slots.find(slot.id))
	assert_eq(copy.name, "Bram’s apprentice, copy")
	_save(copy, 70, HAND)
	assert_eq(slots.find(slot.id).files[HAND].gold(), 50, "the two go their own ways")
	assert_eq(slots.all().size(), 2)
	slots.remove(copy)
	assert_eq(slots.all().size(), 1)
	assert_false(DirAccess.dir_exists_absolute(copy.folder))
	slot.rename("   ")
	assert_eq(slots.find(slot.id).name, "Run 1", "a run always has some name")
	slot.rename("x".repeat(200))
	assert_eq(slots.find(slot.id).name.length(), TownSlot.LONGEST_NAME)


func test_a_new_run_never_takes_a_used_place() -> void:
	var first := _saved_slot(1)
	var second := _saved_slot(2)
	slots.remove(first)
	assert_eq(slots.make_new().id, first.id)
	assert_ne(slots.make_new().id, second.id)


func _saved_slot(gold: int) -> TownSlot:
	var slot := slots.make_new()
	_save(slot, gold, HAND)
	return slots.find(slot.id)


func _save(slot: TownSlot, gold: int, kind: TownSlot.Kind) -> void:
	var run := TownSession.new(TOWN, null, 1).run
	run.gold = gold
	assert_eq(slot.write(TownSaveFile.for_run(run), kind), OK)


func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _clear() -> void:
	for id in DirAccess.get_directories_at(FOLDER):
		slots.remove(slots.find(id))
