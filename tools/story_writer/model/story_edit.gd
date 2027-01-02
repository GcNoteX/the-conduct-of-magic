@tool
class_name StoryEdit
extends RefCounted

## One thing that can be undone: properties that changed together, with what they were before

var name: String

## Each is [thing, property, before, after]
var _parts: Array[Array] = []
var _touched_at := Time.get_ticks_msec()
var _is_closed := false


func _init(new_name: String) -> void:
	name = new_name


## What was changed, or null if it was several things
func thing() -> Object:
	return _parts[0][0] if _parts.size() == 1 else null


func is_empty() -> bool:
	return _parts.is_empty()


func add(thing: Object, property: StringName, before: Variant, after: Variant) -> void:
	_parts.append([thing, property, before, after])


## Whether this is somebody typing in a field, recently enough to go on with it
func is_typing_in(thing: Object, property: StringName, gap: int) -> bool:
	return (
		not _is_closed
		and _parts.size() == 1
		and _parts[0][0] == thing
		and _parts[0][1] == property
		and Time.get_ticks_msec() - _touched_at < gap
	)


func go_on(after: Variant) -> void:
	_parts[0][3] = after
	_touched_at = Time.get_ticks_msec()


func close() -> void:
	_is_closed = true


func undo() -> void:
	for i in range(_parts.size() - 1, -1, -1):
		_parts[i][0].set(_parts[i][1], _parts[i][2])


func redo() -> void:
	for part in _parts:
		part[0].set(part[1], part[3])
	_is_closed = true
