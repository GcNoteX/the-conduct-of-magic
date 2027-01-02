@tool
class_name StoryFiles
extends RefCounted

## Reads the town's content for the story tool and writes it back. The tool works on copies of its
## own, so nothing it changes is seen by the rest of the editor until it's saved. Ids inside the
## files are kept, so saving changes only the lines that are different.

const TOWN_FOLDER := "res://town/content"
const SHAPES_FOLDER := "res://enchanting/content/enchantments"
const ESSENCES_FOLDER := "res://enchanting/content/essences"
const REAGENTS_FOLDER := "res://enchanting/content/reagents"
const TOWN_FILE := "town.tres"
const PEOPLE := "people"
const VISITORS := "visitors"
const QUESTS := "quests"
const STALLS := "stalls"
const GOODS := "goods"

var folder: String
## What went wrong with the last load or save, in plain words
var errors: Array[String] = []

var _loaded: Dictionary[String, Resource] = {}
var _uid := RegEx.create_from_string(' uid="uid://[^"]*"')


func _init(new_folder: String = TOWN_FOLDER) -> void:
	folder = new_folder


## The whole world, fresh from the files, or null if the town can't be read
func read() -> StoryWorld:
	errors.clear()
	_loaded.clear()
	var world := StoryWorld.new()
	world.town = _private(folder.path_join(TOWN_FILE)) as TownDefinition
	if world.town == null or world.town.terrain == null:
		errors.append("The town can’t be read. Is there an error in %s?" % TOWN_FILE)
		return null
	world.people.assign(_all_in(PEOPLE))
	world.visitors.assign(_all_in(VISITORS))
	world.goods.assign(_all_in(GOODS))
	world.shapes.assign(_shared_in(SHAPES_FOLDER))
	world.essences.assign(_shared_in(ESSENCES_FOLDER))
	world.reagents.assign(_shared_in(REAGENTS_FOLDER))
	_loaded.clear()
	return world


## Writes one file, and checks that it can be read again. If it can't, the old one is put back.
func write(thing: Resource) -> bool:
	var path := thing.resource_path
	var before := FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if ResourceSaver.save(thing, path) != OK:
		errors.append("%s can’t be written. Is it open somewhere else?" % path.get_file())
		_put_back(path, before)
		return false
	_drop_new_uids(path, before)
	if ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) == null:
		errors.append("%s came out broken, so the old one was kept." % path.get_file())
		_put_back(path, before)
		return false
	if ResourceLoader.has_cached(path):
		# Whoever has it open sees the new one
		ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_REPLACE)
	return true


func delete(path: String) -> bool:
	if FileAccess.file_exists(path) and DirAccess.remove_absolute(path) != OK:
		errors.append("%s can’t be deleted." % path.get_file())
		return false
	return true


## A path for a new file that nothing uses yet
func free_path(kind: String, id: StringName, taken: Array[String]) -> String:
	var base := folder.path_join(kind).path_join(String(id))
	var out := base + ".tres"
	var number := 2
	while out in taken or FileAccess.file_exists(out):
		out = "%s_%d.tres" % [base, number]
		number += 1
	return out


## The text of every story file as it is now, by path
func texts() -> Dictionary[String, String]:
	var out: Dictionary[String, String] = {}
	var paths: Array[String] = [folder.path_join(TOWN_FILE), folder.path_join("terrain.tres")]
	for kind: String in [PEOPLE, VISITORS, QUESTS, STALLS, GOODS]:
		paths.append_array(_paths_in(folder.path_join(kind)))
	for path in paths:
		out[path] = FileAccess.get_file_as_string(path)
	return out


func _all_in(kind: String) -> Array[Resource]:
	var out: Array[Resource] = []
	for path in _paths_in(folder.path_join(kind)):
		var thing := _private(path)
		if thing != null:
			out.append(thing)
	return out


func _shared_in(path: String) -> Array[Resource]:
	var out: Array[Resource] = []
	for file in _paths_in(path):
		var thing := load(file) as Resource
		if thing != null:
			out.append(thing)
	return out


static func _paths_in(path: String) -> Array[String]:
	var out: Array[String] = []
	if DirAccess.dir_exists_absolute(path):
		for file in DirAccess.get_files_at(path):
			if file.get_extension() == "tres":
				out.append(path.path_join(file))
	out.sort()
	return out


## A copy of a story file that only the tool has, pointing to other such copies
func _private(path: String) -> Resource:
	if _loaded.has(path):
		return _loaded[path]
	var out := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as Resource
	_loaded[path] = out
	if out == null:
		errors.append("%s can’t be read, so it was left out." % path.get_file())
		return null
	_point_to_copies(out)
	return out


func _point_to_copies(thing: Resource) -> void:
	for property in StorySnapshot.stored_properties(thing):
		var value: Variant = thing.get(property)
		if value is Resource:
			var copy := _copy_of(value)
			if copy != value:
				thing.set(property, copy)
		elif value is Array:
			var list: Array = value.duplicate()
			for i in list.size():
				if list[i] is Resource:
					list[i] = _copy_of(list[i])
			thing.set(property, list)


func _copy_of(thing: Resource) -> Resource:
	if thing.is_built_in():
		_point_to_copies(thing)
		return thing
	return _private(thing.resource_path) if _is_story(thing.resource_path) else thing


func _is_story(path: String) -> bool:
	return path.begins_with(folder + "/")


## The editor adds its own ids when it writes a file. Files that had none stay that way, so the
## only lines that change are the ones that say something else.
func _drop_new_uids(path: String, before: String) -> void:
	var text := FileAccess.get_file_as_string(path)
	if not 'uid="uid://' in text or 'uid="uid://' in before:
		return
	_put_back(path, _uid.sub(text, "", true))


func _put_back(path: String, text: String) -> void:
	if text.is_empty():
		# There was none before
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
		return
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(text)
