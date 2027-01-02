class_name MusicPlayer
extends Node

## Plays one music track at a time on the Music bus, cross-fading when the track changes. Going
## back to a track that is still fading out brings it back up, so nothing plays twice.
## It keeps playing while the game is paused, so menus don't cut the music, and fades out by
## itself when its scene closes.

## The current track reached its end, which a looping one never does
signal finished

## Tracks that can be heard at once while the player skips quickly. Then the quietest is cut.
const MOST_VOICES := 4

@export_range(0.0, 5.0) var fade_seconds: float = 1.5
## How long a track takes to come up. A song that starts at its beginning needs hardly any.
@export_range(0.0, 5.0) var fade_in_seconds: float = 1.5
@export_range(-40.0, 6.0) var volume_db: float = -12.0

var _voices: Array[FadingPlayer] = []
## The one playing or fading in, or null for silence. All the others are fading out.
var _current: FadingPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _exit_tree() -> void:
	for voice in _voices:
		voice.finished.disconnect(_on_voice_finished)
		SoundPlayer.take_back(voice)
	_voices.clear()
	_current = null


## Fades from the current track to `stream`, or to silence if it's null. Asking for the track
## that is already playing does nothing, so it carries on from where it is. `from_second` is
## where in the track to start.
func play(stream: AudioStream, from_second: float = 0.0) -> void:
	if stream == current_stream():
		return
	if _current != null:
		_current.fade_to(0.0, fade_seconds)
		_current = null
	if stream == null:
		return
	_current = _voice_of(stream)
	if _current == null:
		_current = _quietest_voice()
		_current.stream = stream
		_current.level = 0.0
		_current.play(from_second)
	_current.full_db = volume_db
	_current.fade_to(1.0, fade_in_seconds)


## The track playing (or fading in) now, or null for silence
func current_stream() -> AudioStream:
	return _current.stream if _current != null else null


## How many seconds into the current track it is
func position() -> float:
	return _current.get_playback_position() if _current != null else 0.0


func _voice_of(stream: AudioStream) -> FadingPlayer:
	for voice in _voices:
		if voice.playing and voice.stream == stream:
			return voice
	var left_over := SoundPlayer.lend_ringing(stream)
	if left_over != null:
		_add_voice(left_over)
	return left_over


func _quietest_voice() -> FadingPlayer:
	for voice in _voices:
		if not voice.playing:
			return voice
	if _voices.size() < MOST_VOICES:
		return _add_voice(SoundPlayer.lend_voice(AudioBuses.MUSIC))
	var best := _voices[0]
	for voice in _voices:
		if voice.level < best.level:
			best = voice
	return best


func _add_voice(voice: FadingPlayer) -> FadingPlayer:
	voice.finished.connect(_on_voice_finished.bind(voice))
	_voices.append(voice)
	return voice


func _on_voice_finished(voice: FadingPlayer) -> void:
	if voice == _current:
		finished.emit()
