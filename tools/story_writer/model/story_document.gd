@tool
class_name StoryDocument
extends RefCounted

## The story being worked on: every change goes through here, so that it can be undone, and only
## files that really changed are saved. A change is always "this property of this thing is now
## that", so a field added to a resource later needs nothing new here.

signal changed
signal saved(paths: Array[String])
## Something was undone, or done again
signal went_back(edit: StoryEdit, is_redo: bool)

## Typing in one field within this many milliseconds is one thing to undo
const TYPING_GAP := 1500
const MOST_UNDO := 400

var world: StoryWorld
var files: StoryFiles

var _done: Array[StoryEdit] = []
var _undone: Array[StoryEdit] = []
## The change being put together out of several, or null
var _open: StoryEdit
var _depth := 0
## What each file said when it was last loaded or saved, by path
var _saved: Dictionary[String, String] = {}
## The files themselves at that time, to notice when something else writes them
var _on_disk: Dictionary[String, String] = {}
var _dirty: Array[Resource] = []
var _deleted: Array[String] = []
var _is_checked := true


func _init(new_files: StoryFiles = null) -> void:
	files = new_files if new_files != null else StoryFiles.new()


## Reads everything again, forgetting unsaved changes. Returns false if it can't be read.
func load_all() -> bool:
	var read := files.read()
	if read == null:
		return false
	world = read
	_done.clear()
	_undone.clear()
	_remember_saved()
	changed.emit()
	return true


# Changing things


## Starts a change made of several, which is undone in one go. Ends with `end`.
func begin(name: String) -> void:
	if _depth == 0:
		_open = StoryEdit.new(name)
	_depth += 1


func end() -> void:
	_depth -= 1
	if _depth > 0:
		return
	var edit := _open
	_open = null
	if not edit.is_empty():
		_push(edit)


## `name` is what the undo button calls it, such as “Words”
func set_value(thing: Object, property: StringName, value: Variant, name: String = "") -> void:
	var before: Variant = thing.get(property)
	if typeof(before) == typeof(value) and before == value:
		return
	if before is Array:
		before = before.duplicate()
	thing.set(property, value)
	if _open != null:
		_open.add(thing, property, before, value)
		return
	var last: StoryEdit = _done.back() if not _done.is_empty() else null
	if last != null and value is String and last.is_typing_in(thing, property, TYPING_GAP):
		last.go_on(value)
		_undone.clear()
		_touch()
		return
	var edit := StoryEdit.new(name)
	edit.add(thing, property, before, value)
	_push(edit)


func insert(
	thing: Object, property: StringName, item: Variant, at: int = -1, name: String = "Add"
) -> void:
	var list: Array = thing.get(property).duplicate()
	list.insert(at if at >= 0 else list.size(), item)
	set_value(thing, property, list, name)


func remove(thing: Object, property: StringName, item: Variant, name: String = "Remove") -> void:
	var list: Array = thing.get(property).duplicate()
	list.erase(item)
	set_value(thing, property, list, name)


## Moves something in a list by a number of places, as far as there is room
func move(thing: Object, property: StringName, item: Variant, by: int) -> void:
	var list: Array = thing.get(property).duplicate()
	var from := list.find(item)
	var to := clampi(from + by, 0, list.size() - 1)
	if from < 0 or to == from:
		return
	list.remove_at(from)
	list.insert(to, item)
	set_value(thing, property, list, "Move")


func can_undo() -> bool:
	return not _done.is_empty()


func can_redo() -> bool:
	return not _undone.is_empty()


func undo_name() -> String:
	return _done.back().name if can_undo() else ""


func redo_name() -> String:
	return _undone.back().name if can_redo() else ""


func undo() -> void:
	if can_undo():
		var edit: StoryEdit = _done.pop_back()
		edit.undo()
		_undone.append(edit)
		_touch()
		went_back.emit(edit, false)


func redo() -> void:
	if can_redo():
		var edit: StoryEdit = _undone.pop_back()
		edit.redo()
		_done.append(edit)
		_touch()
		went_back.emit(edit, true)


# Files


func is_dirty() -> bool:
	_check_dirty()
	return not _dirty.is_empty() or not _deleted.is_empty()


## The files with changes that aren't saved, new ones included
func dirty_files() -> Array[Resource]:
	_check_dirty()
	return _dirty.duplicate()


## The files saving would take away
func deleted_paths() -> Array[String]:
	_check_dirty()
	return _deleted.duplicate()


## What a file said when it was last loaded or saved here, or "" if it's new
func text_on_disk(path: String) -> String:
	return _on_disk.get(path, "")


## Writes what changed. Returns false if something couldn't be written; `files.errors` says what.
func save() -> bool:
	_check_dirty()
	files.errors.clear()
	var paths: Array[String] = []
	for thing in _dirty:
		if not files.write(thing):
			# Nothing that points to a file that isn't there may be written
			_note_saved(paths)
			return false
		paths.append(thing.resource_path)
		_saved[thing.resource_path] = StorySnapshot.text_of(thing)
	for path in _deleted:
		if files.delete(path):
			paths.append(path)
			_saved.erase(path)
	_note_saved(paths)
	return files.errors.is_empty()


## Whether something else has written the story files since they were loaded or saved here
func is_changed_outside() -> bool:
	return files.texts() != _on_disk


## Keeps what is here, and stops asking about what was written by something else. Saving writes
## over all of that, also over files nothing was changed in here.
func keep_mine() -> void:
	var now := files.texts()
	for path in _on_disk:
		if now.get(path, "") != _on_disk[path]:
			_saved.erase(path)
	_on_disk = now
	_is_checked = false


func _push(edit: StoryEdit) -> void:
	_done.append(edit)
	if _done.size() > MOST_UNDO:
		_done.pop_front()
	_undone.clear()
	_touch()


func _touch() -> void:
	_is_checked = false
	changed.emit()


func _note_saved(written: Array[String]) -> void:
	_is_checked = false
	_on_disk = files.texts()
	if not _done.is_empty():
		# Typing on after saving is a new thing to undo
		_done.back().close()
	saved.emit(written)
	changed.emit()


func _remember_saved() -> void:
	_saved.clear()
	for thing in world.files():
		_saved[thing.resource_path] = StorySnapshot.text_of(thing)
	_on_disk = files.texts()
	_is_checked = false


func _check_dirty() -> void:
	if _is_checked:
		return
	_is_checked = true
	_dirty.clear()
	var here: Dictionary[String, bool] = {}
	for thing in world.files():
		var path := thing.resource_path
		here[path] = true
		if _saved.get(path, "") != StorySnapshot.text_of(thing):
			_dirty.append(thing)
	_deleted.clear()
	for path in _saved:
		if not here.has(path):
			_deleted.append(path)
