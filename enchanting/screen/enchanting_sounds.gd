class_name EnchantingSounds
extends Node

## The sounds of enchanting. Threads rise up a scale as they are drawn and go back down when they
## are undone. It compares the board before and after each change, so the rules and the pen don't
## know about sound.

var _board: EnchantingBoard
var _reagents := 0
var _threads := 0
var _placed := 0
var _was_wrong := false


func watch(board: EnchantingBoard) -> void:
	if _board != null:
		_board.changed.disconnect(_on_changed)
		_board.completed.disconnect(_on_completed)
	_board = board
	_remember()
	board.changed.connect(_on_changed)
	board.completed.connect(_on_completed)


func play_enchanted() -> void:
	SoundPlayer.play(Sounds.ITEM_ENCHANTED)


func _on_completed(_enchantment: PlacedEnchantment) -> void:
	SoundPlayer.play(Sounds.ENCHANTMENT_LIT)
	_remember()


func _on_changed() -> void:
	var reagents := _board.reagents.size()
	var threads := _board.threads.size()
	if reagents != _reagents:
		SoundPlayer.play(Sounds.REAGENT_IN if reagents > _reagents else Sounds.REAGENT_OUT)
	elif threads > _threads:
		SoundPlayer.play(Sounds.THREAD_DRAWN, threads - 1)
	elif threads < _threads or _board.placed.size() < _placed:
		SoundPlayer.play(Sounds.THREAD_UNDONE, threads)
	elif not _board.wrong_nodes.is_empty() and not _was_wrong:
		SoundPlayer.play(Sounds.RUNE_WRONG)
	_remember()


func _remember() -> void:
	_reagents = _board.reagents.size()
	_threads = _board.threads.size()
	_placed = _board.placed.size()
	_was_wrong = not _board.wrong_nodes.is_empty()
