@tool
class_name WorkshopHistory
extends RefCounted

## Every change made to a draft, in order, so all of them can be undone and redone

## The draft of one item changed
signal changed(item: WorkshopItem)
## Undo or redo jumped back to this item
signal returned_to(item: WorkshopItem)

const MOST_STEPS := 200
## Typing in the same box within this long is one step to undo
const SAME_STEP_MSEC := 1200

## Each step is {item, label, before, after, key, at}
var _steps: Array[Dictionary] = []
## How many of the steps are done; the rest can be redone
var _done := 0
var _open_step: Dictionary = {}


## Changes an item in one undo step. Steps in a row with the same `key` become one.
func edit(item: WorkshopItem, label: String, change: Callable, key: String = "") -> void:
	begin(item, label, key)
	change.call(item.draft)
	commit()


## Starts a step that takes a while, such as drawing. Call `touch` as the draft changes.
func begin(item: WorkshopItem, label: String, key: String = "") -> void:
	if not _open_step.is_empty():
		commit()
	_open_step = {item = item, label = label, before = item.snapshot(), key = key}


func touch() -> void:
	if not _open_step.is_empty():
		_open_step.item.touch()
		changed.emit(_open_step.item)


func commit() -> void:
	if _open_step.is_empty():
		return
	var step := _open_step
	_open_step = {}
	var item: WorkshopItem = step.item
	item.touch()
	step.after = item.snapshot()
	step.at = Time.get_ticks_msec()
	if _same(step.before, step.after):
		return
	_steps.resize(_done)
	if _joins_last(step):
		_steps[-1].after = step.after
		_steps[-1].at = step.at
	else:
		_steps.append(step)
		if _steps.size() > MOST_STEPS:
			_steps.pop_front()
	_done = _steps.size()
	changed.emit(item)


## Whether something is being drawn right now
func is_mid_step() -> bool:
	return not _open_step.is_empty()


func can_undo() -> bool:
	return _done > 0


func can_redo() -> bool:
	return _done < _steps.size()


## The step that undo would take back, in words, such as "“Colour” on Ruby"
func undo_words() -> String:
	return _in_words(_steps[_done - 1]) if can_undo() else ""


func redo_words() -> String:
	return _in_words(_steps[_done]) if can_redo() else ""


func undo() -> void:
	commit()
	if can_undo():
		_done -= 1
		_go_to(_steps[_done].item, _steps[_done].before)


func redo() -> void:
	commit()
	if can_redo():
		_done += 1
		_go_to(_steps[_done - 1].item, _steps[_done - 1].after)


## Drops every step about one item
func forget(item: WorkshopItem) -> void:
	for i in range(_steps.size() - 1, -1, -1):
		if _steps[i].item == item:
			_steps.remove_at(i)
			if i < _done:
				_done -= 1


func _go_to(item: WorkshopItem, to: Dictionary) -> void:
	item.restore(to)
	changed.emit(item)
	returned_to.emit(item)


func _in_words(step: Dictionary) -> String:
	var title: String = step.item.title()
	# "Delete Ruby" says it all
	return "“%s”" % step.label + ("" if title in step.label else " on %s" % title)


func _joins_last(step: Dictionary) -> bool:
	if _steps.is_empty() or step.key.is_empty():
		return false
	var last := _steps[-1]
	return last.item == step.item and last.key == step.key and step.at - last.at < SAME_STEP_MSEC


func _same(a: Dictionary, b: Dictionary) -> bool:
	return (
		a.worth == b.worth
		and a.deleted == b.deleted
		and ContentSignature.of(a.draft) == ContentSignature.of(b.draft)
	)
