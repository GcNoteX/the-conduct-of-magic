class_name BoardHistory
extends RefCounted

## Every state an EnchantingBoard has been in since it was opened, so the player can go back and
## forward again. One stroke of the pen is one step, however many threads it drew.

signal changed

const LONGEST := 200

## While true, changes wait and count as one step. Set it back to false to record them.
var holding := false:
	set(value):
		holding = value
		if not holding:
			_record()

var _board: EnchantingBoard
## Each is {reagents, placed, threads}
var _states: Array[Dictionary] = []
var _at := 0


func watch(board: EnchantingBoard) -> void:
	if _board != null:
		_board.changed.disconnect(_record)
	_board = board
	_states = [_state()]
	_at = 0
	holding = false
	_board.changed.connect(_record)
	changed.emit()


func can_undo() -> bool:
	return _at > 0


func can_redo() -> bool:
	return _at < _states.size() - 1


func undo() -> void:
	if can_undo():
		_go_to(_at - 1)


func redo() -> void:
	if can_redo():
		_go_to(_at + 1)


func _go_to(index: int) -> void:
	_at = index
	var state := _states[index]
	_board.reagents.assign(state.reagents)
	_board.binding = Binding.grown(_board.essence, _board.reagents)
	_board.placed.assign(state.placed)
	_board.threads = state.threads.duplicate()
	_board.wrong_nodes.clear()
	_board.changed.emit()
	changed.emit()


func _record() -> void:
	if holding or _board == null:
		return
	var now := _state()
	if now == _states[_at]:
		return
	_states.resize(_at + 1)
	_states.append(now)
	if _states.size() > LONGEST:
		_states.pop_front()
	_at = _states.size() - 1
	changed.emit()


func _state() -> Dictionary:
	return {
		reagents = _board.reagents.duplicate(),
		placed = _board.placed.duplicate(),
		threads = _board.threads.duplicate(),
	}
