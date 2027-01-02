class_name SaveStore
extends RefCounted

## Writes save files so that a good one is never lost. Both games use it. A save is written to a
## file beside the real one and read back before it takes its place, and the saves it replaces
## are kept for a while. Reading picks the newest file that can still be read.
##
## What counts as readable is up to the caller: `is_good` is given the path of a file and returns
## whether it holds a whole save.

## How many replaced saves are kept
const KEPT := 3
const MOST_KEPT := 9
## Put before the file's extension, so every copy still opens as the same kind of file
const NEW := "new"
const OLD := "old%d"
const BROKEN := "broken"
## What a text resource may point at and hold: the game's own files and plain data, never code
const OWN_FILES := "res://"
const PLAIN_TYPE := "Resource"
## Ways a text resource can hold code or open another file from inside a value
const CODE_PATTERNS: Array[String] = [
	"GDScript", "CSharpScript", "\\bObject\\s*\\(", "(?<![A-Za-z])Resource\\s*\\("
]


## Writes a save. `make` is given the path to write to and returns an Error.
static func write(path: String, make: Callable, is_good: Callable, kept: int = KEPT) -> Error:
	var err := DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if err != OK:
		return err
	var fresh := beside(path, NEW)
	# Stopped halfway through the last save, the newest copy may only be under its new name
	if not FileAccess.file_exists(path) and FileAccess.file_exists(fresh) and is_good.call(fresh):
		err = DirAccess.rename_absolute(fresh, path)
		if err != OK:
			return err
	err = make.call(fresh)
	if err == OK and not is_good.call(fresh):
		err = ERR_FILE_CORRUPT
	if err != OK:
		_remove(fresh)
		return err
	var has_moved_old := false
	if FileAccess.file_exists(path):
		if is_good.call(path):
			_make_room(path, kept)
			err = DirAccess.rename_absolute(path, beside(path, OLD % 1))
			has_moved_old = err == OK
		else:
			# A broken file is no use as a backup, and would push out a good one
			_remove(beside(path, BROKEN))
			err = DirAccess.rename_absolute(path, beside(path, BROKEN))
	if err == OK:
		err = DirAccess.rename_absolute(fresh, path)
		if err != OK and has_moved_old:
			DirAccess.rename_absolute(beside(path, OLD % 1), path)
	return err


static func write_text(path: String, text: String, is_good: Callable, kept: int = KEPT) -> Error:
	var make := func(at: String) -> Error:
		var file := FileAccess.open(at, FileAccess.WRITE)
		if file == null:
			return FileAccess.get_open_error()
		file.store_string(text)
		var err := file.get_error()
		file.close()
		return err
	return write(path, make, is_good, kept)


## The file to read for a save: the save itself, or the newest copy that is still good. Empty if
## there is none.
static func newest_good(path: String, is_good: Callable) -> String:
	for copy in copies(path):
		if is_good.call(copy):
			return copy
	return ""


## The save and every older copy of it, newest first. A new file that never took its place comes
## second: it is whole if the game stopped between writing and swapping.
static func copies(path: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var names: PackedStringArray = [path, beside(path, NEW)]
	names.append_array(older(path))
	for file in names:
		if FileAccess.file_exists(file):
			out.append(file)
	return out


## The saves this one replaced that are still kept, newest first
static func older(path: String) -> PackedStringArray:
	var out: PackedStringArray = []
	for number in range(1, MOST_KEPT + 1):
		if FileAccess.file_exists(beside(path, OLD % number)):
			out.append(beside(path, OLD % number))
	return out


static func exists(path: String) -> bool:
	return not copies(path).is_empty()


## Removes a save and every copy of it
static func remove(path: String) -> void:
	for copy in copies(path):
		_remove(copy)
	_remove(beside(path, BROKEN))


## Where a copy of a save is kept, such as run.old1.tres for run.tres
static func beside(path: String, mark: String) -> String:
	return "%s.%s.%s" % [path.get_basename(), mark, path.get_extension()]


## Whether the text of a .tres save is only data: no code of its own, and nothing from outside
## the game. Opening one that isn't could run somebody else's code.
static func is_plain(text: String) -> bool:
	for pattern in CODE_PATTERNS:
		if RegEx.create_from_string(pattern).search(text) != null:
			return false
	var parts := RegEx.create_from_string("\\[\\s*(ext_resource|sub_resource)\\b(.*)")
	var value := RegEx.create_from_string('\\b(type|path)\\s*=\\s*"([^"]*)"')
	for part in parts.search_all(text):
		var needed := "path" if part.get_string(1) == "ext_resource" else "type"
		var has_needed := false
		for found in value.search_all(part.get_string(2)):
			if found.get_string(1) != needed:
				continue
			has_needed = true
			var is_fine := found.get_string(2) == PLAIN_TYPE
			if needed == "path":
				is_fine = found.get_string(2).begins_with(OWN_FILES)
				is_fine = is_fine and not found.get_string(2).contains("..")
			if not is_fine:
				return false
		if not has_needed:
			return false
	return true


## Moves every older copy down by one and drops the last
static func _make_room(path: String, kept: int) -> void:
	for number in range(MOST_KEPT, 0, -1):
		var old := beside(path, OLD % number)
		if not FileAccess.file_exists(old):
			continue
		if number >= kept:
			_remove(old)
		else:
			DirAccess.rename_absolute(old, beside(path, OLD % (number + 1)))


static func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
