class_name SoundBoardKey
extends Node

## Opens the sound board over the running game and pauses it. Only debug builds have this.

const ACTION := &"dev_sound_board"
const LAYER := 110

var _layer: CanvasLayer
var _was_paused := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(ACTION) and get_tree().current_scene is not SoundBoard:
		get_viewport().set_input_as_handled()
		if _layer == null:
			open()
		else:
			close()


func open() -> void:
	_was_paused = get_tree().paused
	get_tree().paused = true
	_layer = CanvasLayer.new()
	_layer.layer = LAYER
	var board := SoundBoard.new()
	board.is_over_game = true
	board.closed.connect(close)
	_layer.add_child(board)
	add_child(_layer)


func close() -> void:
	_layer.queue_free()
	_layer = null
	get_tree().paused = _was_paused
