class_name TownSlots
extends RefCounted

## All of the player's town runs on disk. Each has a folder of its own (see TownSlot).

const FOLDER := "user://saves/town"
## Where the one save of versions 1 and 2 was. It is moved into a slot when it's found.
const OLD_SAVE := "user://saves/town_run.tres"
const FIRST_NAME := "My first run"
const SLOT_ID := "run_%d"
const SLOT_NAME := "Run %d"
const COPY_NAME := "%s, copy"
## The slot that prepared states for testing are opened in (see TownStarts)
const TEST_ID := "test"

var folder := FOLDER
var old_save := OLD_SAVE


func _init(new_folder: String = FOLDER, new_old_save: String = OLD_SAVE) -> void:
	folder = new_folder
	old_save = new_old_save
	_move_old_save_in()


## Every run with something in it, the one saved last first
func all() -> Array[TownSlot]:
	var out: Array[TownSlot] = []
	for id in _ids():
		var slot := find(id)
		if not slot.files.is_empty():
			out.append(slot)
	out.sort_custom(
		func(a: TownSlot, b: TownSlot) -> bool: return a.newest().saved_at > b.newest().saved_at
	)
	return out


func find(id: String) -> TownSlot:
	return TownSlot.read(folder.path_join(id))


## Runs whose files are all damaged. They are left alone, and only counted.
func count_broken() -> int:
	var out := 1 if FileAccess.file_exists(old_save) else 0
	for id in _ids():
		var slot := find(id)
		if slot.has_damaged_files():
			out += 1
	return out


## A place for a new run. Nothing is written until the run is saved.
func make_new() -> TownSlot:
	var number := 1
	while DirAccess.dir_exists_absolute(folder.path_join(SLOT_ID % number)):
		number += 1
	var out := TownSlot.new()
	out.id = SLOT_ID % number
	out.folder = folder.path_join(out.id)
	out.name = SLOT_NAME % number
	return out


## Makes a second run that starts from where this one is
func copy(slot: TownSlot) -> TownSlot:
	var out := make_new()
	if DirAccess.make_dir_recursive_absolute(out.folder) != OK:
		return null
	for kind: TownSlot.Kind in slot.files:
		if DirAccess.copy_absolute(slot.files[kind].path, out.path_of(kind)) != OK:
			remove(out)
			return null
	out.rename(COPY_NAME % slot.name)
	return find(out.id)


func remove(slot: TownSlot) -> void:
	for file in DirAccess.get_files_at(slot.folder):
		DirAccess.remove_absolute(slot.folder.path_join(file))
	DirAccess.remove_absolute(slot.folder)


## The save of an older version of the game becomes a run like any other. The old file is only
## moved once its run is safe in the new place, and it's kept beside the new files.
func _move_old_save_in() -> void:
	var file := TownSaveFile.open(old_save) if not old_save.is_empty() else null
	if file == null:
		return
	var slot := make_new()
	if DirAccess.make_dir_recursive_absolute(slot.folder) != OK:
		return
	var path := slot.path_of(TownSlot.Kind.HAND)
	if SaveStore.write_text(path, file.as_text(), TownSaveFile.is_whole) != OK:
		remove(slot)
		return
	slot.rename(FIRST_NAME)
	DirAccess.rename_absolute(old_save, slot.folder.path_join(old_save.get_file()))


func _ids() -> PackedStringArray:
	if not DirAccess.dir_exists_absolute(folder):
		return []
	return DirAccess.get_directories_at(folder)
