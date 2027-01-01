class_name MusicPlaylist
extends Node

## Plays songs one after another in the background, with a short silence between them, and starts
## over after the last. It uses a MusicPlayer, so it's on the Music bus.

signal track_changed(track: MusicTrack)

@export var tracks: Array[MusicTrack] = []
@export_range(0.0, 60.0) var silence_seconds: float = 5.0
@export_range(-40.0, 6.0) var volume_db: float = -16.0

var _player: MusicPlayer
var _pause: Timer
var _index := 0
var _is_on := true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = MusicPlayer.new()
	_player.volume_db = volume_db
	add_child(_player)
	_player.finished.connect(_on_finished)
	_pause = Timer.new()
	_pause.one_shot = true
	_pause.timeout.connect(skip)
	add_child(_pause)
	if not tracks.is_empty():
		_index = randi_range(0, tracks.size() - 1)
		_play()


func current() -> MusicTrack:
	return tracks[_index] if not tracks.is_empty() else null


func is_on() -> bool:
	return _is_on


func set_on(value: bool) -> void:
	_is_on = value
	_play()


## Goes to the next song
func skip() -> void:
	if tracks.is_empty():
		return
	_index = (_index + 1) % tracks.size()
	_play()


func _play() -> void:
	_pause.stop()
	_player.play(current().stream if _is_on and current() != null else null)
	track_changed.emit(current())


func _on_finished() -> void:
	# Forgetting the song lets it be played again if it's the only one
	_player.play(null)
	_pause.start(maxf(silence_seconds, 0.05))
