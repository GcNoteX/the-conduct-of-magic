class_name TownSlot
extends RefCounted

## One of the player's town runs on disk: its name, the save they made by hand, and the autosave.
## The two never replace each other.

enum Kind { HAND, AUTO }

const FILES: Dictionary[Kind, String] = {Kind.HAND: "saved.json", Kind.AUTO: "autosave.json"}
## How many replaced saves of each kind are kept
const KEPT: Dictionary[Kind, int] = {Kind.HAND: 3, Kind.AUTO: 5}
## A save from before the game changed something in it, kept for good
const BEFORE := "before_%d.json"
const NAME_FILE := "name.txt"
const LONGEST_NAME := 40

var folder := ""
var id := ""
var name := "":
	set(value):
		name = value.strip_edges().left(LONGEST_NAME)
## The newest good file of each kind, if there is one. Older copies are in `earlier`.
var files: Dictionary[Kind, TownSaveFile] = {}
## Whether an older copy is used because the newest one was damaged
var is_recovered := false


static func read(new_folder: String) -> TownSlot:
	var out := TownSlot.new()
	out.folder = new_folder
	out.id = new_folder.get_file()
	var is_named := func(file: String) -> bool:
		return not FileAccess.get_file_as_string(file).strip_edges().is_empty()
	var name_file := SaveStore.newest_good(new_folder.path_join(NAME_FILE), is_named)
	if name_file.is_empty():
		out.name = out.id.capitalize()
	else:
		out.name = FileAccess.get_file_as_string(name_file)
	for kind: Kind in FILES:
		var path := out.path_of(kind)
		var good := SaveStore.newest_good(path, TownSaveFile.is_whole)
		if not good.is_empty():
			out.files[kind] = TownSaveFile.open(good)
			out.is_recovered = out.is_recovered or good != path
	return out


func path_of(kind: Kind) -> String:
	return folder.path_join(FILES[kind])


func newest() -> TownSaveFile:
	var out: TownSaveFile = null
	for file: TownSaveFile in files.values():
		if out == null or file.saved_at > out.saved_at:
			out = file
	return out


## Whether there are files here although none of them can be read
func has_damaged_files() -> bool:
	return (
		files.is_empty()
		and FILES.keys().any(func(kind: Kind) -> bool: return SaveStore.exists(path_of(kind)))
	)


## The saves that were replaced but are still kept, newest first
func earlier() -> Array[TownSaveFile]:
	var paths: PackedStringArray = []
	for kind: Kind in FILES:
		paths.append_array(SaveStore.older(path_of(kind)))
	for file in DirAccess.get_files_at(folder):
		if file.match(BEFORE.replace("%d", "*")):
			paths.append(folder.path_join(file))
	var out: Array[TownSaveFile] = []
	# The same save can be here twice, as a replaced one and as one kept for good
	var seen: Dictionary[float, bool] = {}
	for file: TownSaveFile in files.values():
		seen[file.saved_at] = true
	for path in paths:
		var file := TownSaveFile.open(path)
		if file != null and not seen.has(file.saved_at):
			seen[file.saved_at] = true
			out.append(file)
	out.sort_custom(func(a: TownSaveFile, b: TownSaveFile) -> bool: return a.saved_at > b.saved_at)
	return out


func is_auto(file: TownSaveFile) -> bool:
	return file.path.get_file().begins_with(FILES[Kind.AUTO].get_basename())


## Keeps a copy of a file that had to be changed to open it
func keep_as_it_was(file: TownSaveFile) -> void:
	var copy := folder.path_join(BEFORE % int(file.saved_at * 1000.0))
	if not FileAccess.file_exists(copy):
		SaveStore.write_text(copy, file.as_text(), TownSaveFile.is_whole)


func write(file: TownSaveFile, kind: Kind) -> Error:
	if not FileAccess.file_exists(folder.path_join(NAME_FILE)):
		rename(name)
	return SaveStore.write_text(path_of(kind), file.as_text(), TownSaveFile.is_whole, KEPT[kind])


func rename(new_name: String) -> Error:
	name = new_name
	if name.is_empty():
		name = id.capitalize()
	var is_named := func(_file: String) -> bool: return true
	return SaveStore.write_text(folder.path_join(NAME_FILE), name, is_named, 1)
