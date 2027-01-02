@tool
class_name ContentSaver
extends RefCounted

## Writes drafts to the game's files. Only what really changed is written, so the differences in
## git stay small, and a file that doesn't come out right is put back as it was.

const UID_IN_HEADER := '(?m)^(\\[(?:gd_resource|ext_resource)[^\\n]*?) uid="[^"]*"'

## The files written or removed by the last save
var written: Array[String] = []


## Saves every changed item. Returns what went wrong, or "" if nothing did.
func save_all(library: WorkshopLibrary) -> String:
	return save(library, library.changed_items())


func save(library: WorkshopLibrary, items: Array[WorkshopItem]) -> String:
	written.clear()
	var gone: Dictionary[EnchantmentShape, int] = {}
	for item in items:
		if item.deleted and item.saved_worth != 0:
			gone[item.saved as EnchantmentShape] = 0
	# The town lets go of them first, so it never names a file that isn't there
	var town_problem := "" if gone.is_empty() else _save_worths(library.town, gone)
	if not town_problem.is_empty():
		return town_problem
	var worths: Dictionary[EnchantmentShape, int] = {}
	var priced: Array[WorkshopItem] = []
	for item in items:
		var problem := ""
		if item.deleted:
			problem = _remove(library, item)
		elif item.is_new() or ContentSignature.of(item.draft) != ContentSignature.of(item.saved):
			problem = _write(item, library.file_for(item))
		if not problem.is_empty():
			return problem
		if item.deleted:
			continue
		if item.worth == item.saved_worth:
			item.settle()
		else:
			worths[item.saved as EnchantmentShape] = item.worth
			priced.append(item)
	if worths.is_empty():
		return ""
	var problem := _save_worths(library.town, worths)
	if problem.is_empty():
		for item in priced:
			item.settle()
	return problem


func _write(item: WorkshopItem, path: String) -> String:
	var target: Resource = item.saved
	if item.is_new():
		if FileAccess.file_exists(path):
			return "There is already a file called %s." % path.get_file()
		target = item.draft.duplicate(true)
	else:
		merge_into(target, item.draft)
	var problem := write_resource(target, path)
	if not problem.is_empty():
		if not item.is_new():
			# What the game has in memory goes back to what the file still says
			merge_into(target, ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE))
		return problem
	if item.is_new():
		target.take_over_path(path)
		item.path = path
		item.saved = target
	return ""


func _remove(library: WorkshopLibrary, item: WorkshopItem) -> String:
	var problem := DirAccess.remove_absolute(ProjectSettings.globalize_path(item.path))
	if problem != OK:
		return "%s couldn’t be deleted: %s." % [item.path.get_file(), error_string(problem)]
	written.append(item.path)
	library.forget_file(item)
	return ""


## Changes what stalls pay, and nothing else in the town's file. It is read afresh, so changes
## another tool is still working on aren't saved by accident.
func _save_worths(town: TownDefinition, worths: Dictionary[EnchantmentShape, int]) -> String:
	var path := town.resource_path
	var on_disk: TownDefinition = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	for target: TownDefinition in [on_disk, town]:
		for shape in worths:
			if worths[shape] == 0:
				target.shape_worth.erase(shape)
			else:
				target.shape_worth[shape] = worths[shape]
	return write_resource(on_disk, path)


## Writes one resource to a file, checks that it reads back the same, and puts the old file back if
## it doesn't. Returns what went wrong, or "".
func write_resource(resource: Resource, path: String) -> String:
	var before: Variant = null
	if FileAccess.file_exists(path):
		before = FileAccess.get_file_as_bytes(path)
	var error := ResourceSaver.save(resource, path)
	if error != OK:
		_put_back(path, before)
		return "%s couldn’t be written: %s." % [path.get_file(), error_string(error)]
	_drop_uids(path, before)
	var check := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	if check == null or ContentSignature.of(check) != ContentSignature.of(resource):
		_put_back(path, before)
		return "%s didn’t come out right, so it was left as it was." % path.get_file()
	written.append(path)
	return ""


## The editor adds a uid to every line that names a file. The game's content doesn't have them, so
## they'd make a one-word change look like a rewrite.
func _drop_uids(path: String, before: Variant) -> void:
	if before != null and (before as PackedByteArray).get_string_from_utf8().contains(' uid="'):
		return
	var text := FileAccess.get_file_as_string(path)
	var finder := RegEx.create_from_string(UID_IN_HEADER)
	var clean := finder.sub(text, "$1", true)
	if clean != text:
		_store(path, clean.to_utf8_buffer())


func _put_back(path: String, before: Variant) -> void:
	if before == null:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	else:
		_store(path, before)


func _store(path: String, bytes: PackedByteArray) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_buffer(bytes)


## Makes `target` say what `source` says, leaving alone every part that already does, so its file
## keeps its order and names
static func merge_into(target: Resource, source: Resource) -> void:
	for field in ContentSignature.fields(source):
		target.set(field, _merged(target.get(field), source.get(field)))


static func _merged(old: Variant, new: Variant) -> Variant:
	if ContentSignature.of_value(old) == ContentSignature.of_value(new):
		return old
	if new is Resource:
		if ContentSignature.has_own_file(new):
			return new
		if (
			old is Resource
			and old.get_script() == new.get_script()
			and not ContentSignature.has_own_file(old)
		):
			merge_into(old, new)
			return old
		return new.duplicate(true)
	if new is Array:
		var out: Array = new.duplicate()
		for i in out.size():
			out[i] = _merged(old[i] if i < old.size() else null, new[i])
		return out
	if new is Dictionary:
		var out: Dictionary = new.duplicate()
		for key: Variant in out:
			out[key] = _merged(old.get(key), new[key])
		return out
	return new
