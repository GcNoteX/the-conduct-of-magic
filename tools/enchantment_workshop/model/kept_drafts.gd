@tool
class_name KeptDrafts
extends Resource

## Unsaved work, kept in a file outside the game so closing the workshop never loses it. The next
## time it opens, the work is there again, still unsaved.

const FILE := "user://enchantment_workshop_drafts.tres"
## Added to the name of a file that can't be read, so new drafts don't take its place
const UNREADABLE := ".unreadable"
const REPAIRED := ".repaired.tres"

@export var kinds: Array[WorkshopItem.Kind] = []
## The files they belong to, or "" for something new
@export var paths: PackedStringArray = []
@export var drafts: Array[Resource] = []
@export var worths: PackedInt32Array = []
@export var deleted: Array[bool] = []
@export var file_marks: PackedStringArray = []


static func keep(library: WorkshopLibrary, file: String = FILE) -> void:
	var out := KeptDrafts.new()
	for item in library.changed_items():
		out.kinds.append(item.kind)
		out.paths.append(item.path)
		out.drafts.append(item.draft.duplicate(true))
		out.worths.append(item.worth)
		out.deleted.append(item.deleted)
		out.file_marks.append(item.file_mark)
	if out.drafts.is_empty():
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	else:
		ResourceSaver.save(out, file)


## A picture or something else the drafts use may be gone by now. They come back without it.
static func _read(file: String) -> KeptDrafts:
	var text := FileAccess.get_file_as_string(file)
	var is_whole := true
	for found in RegEx.create_from_string("\\[ext_resource [^\\n]*\\]\\n").search_all(text):
		var line := found.get_string()
		if ResourceLoader.exists(_word_after(line, " uid=")):
			continue
		if not ResourceLoader.exists(_word_after(line, " path=")):
			is_whole = false
			text = text.replace(line, "")
			text = text.replace('ExtResource("%s")' % _word_after(line, " id="), "null")
	if is_whole:
		return ResourceLoader.load(file, "", ResourceLoader.CACHE_MODE_IGNORE) as KeptDrafts
	var repaired := FileAccess.open(file + REPAIRED, FileAccess.WRITE)
	if repaired == null:
		return null
	repaired.store_string(text)
	repaired.close()
	var out := ResourceLoader.load(file + REPAIRED, "", ResourceLoader.CACHE_MODE_IGNORE)
	DirAccess.remove_absolute(file + REPAIRED)
	return out as KeptDrafts


static func _word_after(line: String, name: String) -> String:
	return line.get_slice(name + '"', 1).get_slice('"', 0) if name + '"' in line else ""


## Brings kept work back as steps that can be undone. Returns how many things it brought back.
static func bring_back(library: WorkshopLibrary, file: String = FILE) -> int:
	if not FileAccess.file_exists(file):
		return 0
	var kept := _read(file)
	if kept == null:
		DirAccess.rename_absolute(file, file + UNREADABLE)
		return 0
	var out := 0
	for i in kept.drafts.size():
		var draft := kept.drafts[i]
		if draft == null:
			continue
		var item := library.find_path(kept.paths[i])
		if item == null:
			if kept.deleted[i]:
				continue
			draft.set(&"id", library.free_id(kept.kinds[i], draft.get(&"display_name")))
			item = library.add(kept.kinds[i], draft)
		library.history.begin(item, "Bring back %s" % item.title())
		item.draft = draft
		item.worth = kept.worths[i]
		item.deleted = kept.deleted[i]
		if not item.is_new():
			item.file_mark = kept.file_marks[i]
		library.history.commit()
		out += 1
	return out
