@tool
class_name StoryUnsaved
extends RefCounted

## Everything that isn't saved yet, kept in a file outside the project while the writer types, so
## nothing is lost if the tool or the editor stops. The next time the tool opens it's there again,
## still unsaved, as one thing to undo. Things are written down as plain values, because what is
## new points to files that aren't there yet.

const FOLDER := "user://story_writer"
const BROUGHT_BACK := "Brought back what wasn’t saved last time: %s. Undo leaves it out."
const LOOK_FIRST := " %s changed since then, so look before you save."


## Each story folder has a file of its own, so tests never touch the real one
static func path_for(folder: String) -> String:
	return FOLDER.path_join("unsaved_%s.txt" % folder.md5_text().left(8))


## Writes down what isn't saved, or takes the file away if everything is
static func keep(document: StoryDocument) -> void:
	var path := path_for(document.files.folder)
	if not document.is_dirty():
		forget(document.files.folder)
		return
	var things: Array[Dictionary] = []
	for thing in document.dirty_files():
		var entry := _written(thing, true) as Dictionary
		entry["path"] = thing.resource_path
		entry["before"] = document.text_on_disk(thing.resource_path)
		things.append(entry)
	DirAccess.make_dir_recursive_absolute(FOLDER)
	# Written next to the old one first, so that stopping half-way never spoils it
	var fresh := path + ".new"
	var file := FileAccess.open(fresh, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(var_to_str({"things": things, "deleted": document.deleted_paths()}))
	file.close()
	DirAccess.rename_absolute(fresh, path)


static func forget(folder: String) -> void:
	var path := path_for(folder)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)


## Puts what was kept into the story. Returns what to tell the writer, or "" if there was nothing.
static func bring_back(document: StoryDocument) -> String:
	var path := path_for(document.files.folder)
	if not FileAccess.file_exists(path):
		return ""
	var kept: Variant = str_to_var(FileAccess.get_file_as_string(path))
	if kept is not Dictionary or not kept.has("things") or not kept.has("deleted"):
		return ""
	var here: Dictionary[String, Resource] = {}
	for thing in document.world.files():
		here[thing.resource_path] = thing
	document.begin("What wasn’t saved")
	for entry: Dictionary in kept.things:
		if not here.has(entry.path):
			here[entry.path] = _new_thing(document, entry)
	for entry: Dictionary in kept.things:
		if here[entry.path] != null:
			_fill(document, here[entry.path], entry, here)
	for deleted: String in kept.deleted:
		_take_out(document, here.get(deleted))
	document.end()
	if not document.is_dirty():
		# Saved some other way by now. Kept any longer, it would come back over newer words.
		forget(document.files.folder)
		return ""
	return _told(document, kept.things)


static func _told(document: StoryDocument, entries: Array) -> String:
	var names: PackedStringArray = []
	var changed: PackedStringArray = []
	for thing in document.dirty_files():
		var name := StoryWorld.name_of(thing)
		if not name.is_empty():
			names.append(name)
	for entry: Dictionary in entries:
		if document.text_on_disk(entry.path) != entry.before:
			changed.append(String(entry.path).get_file())
	var out := BROUGHT_BACK % (", ".join(names) if not names.is_empty() else "the map")
	return out + (LOOK_FIRST % ", ".join(changed) if not changed.is_empty() else "")


## Something that had no file yet
static func _new_thing(document: StoryDocument, entry: Dictionary) -> Resource:
	var out := _new_from(entry)
	if out == null:
		return null
	out.set_path_cache(entry.path)
	# The other kinds are listed in the town, which is kept too
	if out is PersonDefinition:
		document.insert(document.world, &"people", out)
	elif out is VisitorNeed:
		document.insert(document.world, &"visitors", out)
	elif out is GoodsDefinition:
		document.insert(document.world, &"goods", out)
	return out


static func _take_out(document: StoryDocument, thing: Resource) -> void:
	if thing is PersonDefinition:
		document.remove(document.world, &"people", thing)
	elif thing is VisitorNeed:
		document.remove(document.world, &"visitors", thing)
	elif thing is GoodsDefinition:
		document.remove(document.world, &"goods", thing)


static func _new_from(entry: Dictionary) -> Resource:
	if not ResourceLoader.exists(entry.script):
		return null
	return (load(entry.script) as GDScript).new()


static func _fill(
	document: StoryDocument, thing: Resource, entry: Dictionary, here: Dictionary[String, Resource]
) -> void:
	for property: StringName in entry.says:
		if property not in StorySnapshot.stored_properties(thing):
			continue
		var now: Variant = thing.get(property)
		var value: Variant = _read(entry.says[property], now, here)
		if value is Array and now is Array:
			_add_from_elsewhere(value, now, entry.before)
		if StorySnapshot.text_of_value(value) != StorySnapshot.text_of_value(now):
			document.set_value(thing, property, value)


## Keeps what something else, such as git, has put in a list since: the file didn't name it before
static func _add_from_elsewhere(list: Array, now: Array, before: String) -> void:
	for item: Variant in now:
		if item is not Resource or item in list:
			continue
		var name: String = item.resource_scene_unique_id
		if not item.is_built_in():
			name = item.resource_path
		if not '"%s"' % name in before:
			list.append(item)


## Anything as plain values. Resources, lists and dictionaries become dictionaries that say so.
static func _written(value: Variant, is_top: bool = false) -> Variant:
	if value is Resource:
		if not is_top and not value.is_built_in():
			return {"file": value.resource_path}
		var says: Dictionary[StringName, Variant] = {}
		for property in StorySnapshot.stored_properties(value):
			says[property] = _written(value.get(property))
		var script: Script = value.get_script()
		return {"script": script.resource_path, "id": value.resource_scene_unique_id, "says": says}
	if value is Array:
		return {"list": value.map(func(part: Variant) -> Variant: return _written(part))}
	if value is Dictionary:
		var pairs: Array[Array] = []
		for key: Variant in value:
			pairs.append([_written(key), _written(value[key])])
		return {"pairs": pairs}
	return value


## The other way around. `like` is what the property holds now, which knows its own type.
static func _read(kept: Variant, like: Variant, here: Dictionary[String, Resource]) -> Variant:
	if kept is not Dictionary:
		return kept
	if kept.has("list"):
		var list: Array = like.duplicate() if like is Array else []
		list.clear()
		for part: Variant in kept.list:
			var item: Variant = _read(part, null, here)
			# Something it points to may be gone by now
			if item != null:
				list.append(item)
		return list
	if kept.has("pairs"):
		var out: Dictionary = like.duplicate() if like is Dictionary else {}
		out.clear()
		for pair: Array in kept.pairs:
			out[_read(pair[0], null, here)] = _read(pair[1], null, here)
		return out
	return _read_resource(kept, here)


static func _read_resource(kept: Dictionary, here: Dictionary[String, Resource]) -> Resource:
	if kept.has("file"):
		if here.has(kept.file):
			return here[kept.file]
		return load(kept.file) if ResourceLoader.exists(kept.file) else null
	var out := _new_from(kept)
	if out == null:
		return null
	# With its old id, saving changes only the lines that are different
	out.resource_scene_unique_id = kept.id
	for property: StringName in kept.says:
		out.set(property, _read(kept.says[property], out.get(property), here))
	return out
