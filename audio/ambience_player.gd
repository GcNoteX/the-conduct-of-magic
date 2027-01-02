class_name AmbiencePlayer
extends Node

## Plays the sounds of a place under everything else and fades between them as the listener and
## the time of day move. It goes on while the game is paused, and fades out by itself when its
## scene closes.

## From silence to full. Slow enough that walking past something never sounds sudden.
@export_range(0.0, 10.0) var fade_seconds: float = 3.0
@export var layers: Array[AmbienceLayer] = []

var _voices: Dictionary[AmbienceLayer, FadingPlayer] = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for layer in layers:
		var voice := SoundPlayer.lend_ringing(layer.stream)
		if voice == null:
			voice = SoundPlayer.lend_voice(AudioBuses.AMBIENCE)
			voice.stream = layer.stream
		_voices[layer] = voice


func _exit_tree() -> void:
	for layer in _voices:
		SoundPlayer.take_back(_voices[layer])
	_voices.clear()


## Says where the listener is and how dark it is. `loudness` turns all of it down, from 1 to 0,
## for when the player is busy with something else.
func listen(point: Vector2, darkness: float, loudness: float = 1.0) -> void:
	for layer in _voices:
		var voice := _voices[layer]
		voice.full_db = layer.volume_db
		voice.fade_to(layer.level_at(point, darkness) * loudness, fade_seconds)
		if voice.target > 0.0 and not voice.playing and layer.stream != null:
			# Starting anywhere in it keeps the same moment from being heard every time
			voice.play(randf() * layer.stream.get_length())


## How loud a layer is now, from 0 to 1
func level_of(layer: AmbienceLayer) -> float:
	return _voices[layer].level
