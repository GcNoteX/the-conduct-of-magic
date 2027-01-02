class_name MusicPlaylist
extends Node

## Plays songs one after another in the background, with a short silence between them, and starts
## over after the last. It uses a MusicPlayer, so it's on the Music bus. Turned off and on again,
## or left for another screen and come back to, it goes on where it was.

signal track_changed(track: MusicTrack)

## A song that starts at its beginning only needs to come up fast enough not to click
const SONG_START_SECONDS := 0.2

## The song that was playing when a playlist was last closed, and how far along it was
static var _last_track: MusicTrack
static var _last_position := 0.0

@export var tracks: Array[MusicTrack] = []
@export_range(0.0, 60.0) var silence_seconds: float = 5.0
@export_range(-40.0, 6.0) var volume_db: float = -16.0

var _player: MusicPlayer
var _pause: Timer
var _index := 0
var _is_on := true
## Where in the song to go on from
var _position := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_is_on = Settings.music_on
	_player = MusicPlayer.new()
	_player.volume_db = volume_db
	add_child(_player)
	_player.finished.connect(_on_finished)
	_pause = Timer.new()
	_pause.one_shot = true
	_pause.timeout.connect(_play)
	add_child(_pause)
	if tracks.is_empty():
		return
	_index = tracks.find(_last_track)
	_position = _last_position
	if _index < 0:
		_index = randi_range(0, tracks.size() - 1)
		_position = current().starts_at
	_play()


func _process(_delta: float) -> void:
	if _player.current_stream() != null:
		_position = _player.position()


func _exit_tree() -> void:
	_last_track = current()
	_last_position = _position
	SoundPlayer.song_shift = 0


func current() -> MusicTrack:
	return tracks[_index] if not tracks.is_empty() else null


func is_on() -> bool:
	return _is_on


func set_on(value: bool) -> void:
	_is_on = value
	_play()


## The player turning the music on or off, which is remembered
func toggle() -> void:
	set_on(not _is_on)
	Settings.music_on = _is_on


## Goes to the next song
func skip() -> void:
	if tracks.is_empty():
		return
	_to_next()
	_play()


func _to_next() -> void:
	_index = (_index + 1) % tracks.size()
	_position = current().starts_at


func _play() -> void:
	_pause.stop()
	var is_playing := _is_on and current() != null
	var is_start := is_playing and _position <= current().starts_at
	_player.fade_in_seconds = SONG_START_SECONDS if is_start else _player.fade_seconds
	_player.play(current().stream if is_playing else null, _position)
	SoundPlayer.song_shift = current().sounds_shift if is_playing else 0
	track_changed.emit(current())


func _on_finished() -> void:
	# Forgetting the song lets it be played again if it's the only one
	_player.play(null)
	_to_next()
	_pause.start(maxf(silence_seconds, 0.05))
