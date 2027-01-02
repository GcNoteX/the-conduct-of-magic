extends Node
## SoundPlayer: owns every short sound in the game. Anything can ask it to play a SoundEffect
## (see Sounds for all of them) and it decides whether and how: which take, how many at once, and
## how much the music makes room. It is an autoload so a sound isn't cut off when the scene that
## asked for it closes, and so every button in every scene sounds the same.

## A take picked at random, but not the one heard last
const ANY_TAKE := -1
## Sounds that can be heard at once, of all kinds together
const VOICES := 24
## A sound that gives way to a newer one fades this quickly, which is too short to notice but
## long enough not to click
const GIVE_WAY_SECONDS := 0.06
## How long music and the sounds of a place take to fade after their scene has closed
const RING_SECONDS := 1.0
## How quickly the music makes room, and how slowly it comes back, in decibels each second
const DUCK_SPEED := 18.0
const RETURN_SPEED := 4.0

## How many semitones sounds with notes in them move, to fit the song that's playing
var song_shift := 0

var _voices: Array[FadingPlayer] = []
## What each voice is playing; a voice that is giving way isn't in here any more
var _effects: Dictionary[FadingPlayer, SoundEffect] = {}
## Voices of scenes that have closed, fading out
var _ringing: Array[FadingPlayer] = []
var _started: Dictionary[FadingPlayer, float] = {}
var _last_played: Dictionary[SoundEffect, float] = {}
var _last_take: Dictionary[SoundEffect, int] = {}
var _now := 0.0
var _duck: AudioEffectAmplify


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in VOICES:
		var voice := FadingPlayer.new()
		add_child(voice)
		_voices.append(voice)
	_duck = _find_duck()
	add_child(InterfaceSounds.new())
	if OS.is_debug_build():
		add_child(SoundBoardKey.new())


func _process(delta: float) -> void:
	_now += delta
	var wanted := 0.0
	for voice: FadingPlayer in _effects.keys():
		if voice.playing:
			wanted = maxf(wanted, _effects[voice].ducks_music_db)
		else:
			_effects.erase(voice)
	for voice: FadingPlayer in _ringing.duplicate():
		if not voice.playing:
			_ringing.erase(voice)
			voice.queue_free()
	if _duck != null:
		var speed := DUCK_SPEED if -_duck.volume_db < wanted else RETURN_SPEED
		_duck.volume_db = move_toward(_duck.volume_db, -wanted, speed * minf(delta, 0.1))


func _exit_tree() -> void:
	for voice in _voices:
		voice.stop()
		voice.stream = null


## Plays a sound, unless it was heard too shortly ago. `take` picks one, for sounds whose takes
## are the notes of a scale; past the last it stays on the last. Returns whether it played.
func play(effect: SoundEffect, take: int = ANY_TAKE) -> bool:
	if effect == null or effect.takes.is_empty() or is_resting(effect):
		return false
	_make_room_for(effect)
	var voice := _free_voice()
	var index := (
		_next_take(effect) if take == ANY_TAKE else clampi(take, 0, effect.takes.size() - 1)
	)
	_last_take[effect] = index
	_last_played[effect] = _now
	_effects[voice] = effect
	_started[voice] = _now
	voice.stream = effect.takes[index]
	voice.bus = effect.bus
	voice.pitch_scale = _pitch_of(effect)
	voice.full_db = (
		effect.volume_db + randf_range(-effect.volume_variation_db, effect.volume_variation_db)
	)
	voice.level = 1.0
	voice.fade_to(1.0, 0.0)
	voice.play()
	return true


## Whether a sound was played so shortly ago that it would be skipped
func is_resting(effect: SoundEffect) -> bool:
	return _last_played.has(effect) and _now - _last_played[effect] < effect.cooldown


## How many of a sound can be heard now, leaving out any that are giving way
func count_of(effect: SoundEffect) -> int:
	return _voices_of(effect).size()


## Whether something worth hearing started at this very moment. Pointing at a button isn't.
func has_just_played() -> bool:
	return _last_played.keys().any(
		func(e: SoundEffect) -> bool: return e != Sounds.BUTTON_HOVER and _last_played[e] == _now
	)


## Fades a sound out early
func stop(effect: SoundEffect, seconds: float = 0.3) -> void:
	for voice in _voices_of(effect):
		_give_way(voice, seconds)


## A voice for something long, such as a song, that belongs to a scene. It lives here so that it
## can fade out after the scene has closed. Give it back with take_back().
func lend_voice(bus: StringName) -> FadingPlayer:
	var voice := FadingPlayer.new()
	voice.bus = bus
	voice.level = 0.0
	voice.target = 0.0
	add_child(voice)
	return voice


## Fades out a voice that was lent, and then removes it
func take_back(voice: FadingPlayer) -> void:
	if voice.playing and voice.level > 0.0:
		voice.fade_to(0.0, RING_SECONDS)
		_ringing.append(voice)
	else:
		voice.queue_free()


## The voice that is still fading out with this, if there is one, lent again. A scene that opens
## with the same song as the last one goes on with it that way.
func lend_ringing(stream: AudioStream) -> FadingPlayer:
	for voice in _ringing:
		if voice.playing and voice.stream == stream:
			_ringing.erase(voice)
			return voice
	return null


func _voices_of(effect: SoundEffect) -> Array[FadingPlayer]:
	return _voices.filter(
		func(v: FadingPlayer) -> bool: return v.playing and _effects.get(v) == effect
	)


func _make_room_for(effect: SoundEffect) -> void:
	var same := _voices_of(effect)
	same.sort_custom(_is_older)
	for i in same.size() - effect.most_at_once + 1:
		_give_way(same[i], GIVE_WAY_SECONDS)


func _give_way(voice: FadingPlayer, seconds: float) -> void:
	_effects.erase(voice)
	voice.fade_to(0.0, seconds)


## A voice that is silent, or else the one that has been playing the longest
func _free_voice() -> FadingPlayer:
	var oldest := _voices[0]
	for voice in _voices:
		if not voice.playing:
			return voice
		if _is_older(voice, oldest):
			oldest = voice
	_effects.erase(oldest)
	return oldest


func _is_older(a: FadingPlayer, b: FadingPlayer) -> bool:
	return _started.get(a, 0.0) < _started.get(b, 0.0)


func _next_take(effect: SoundEffect) -> int:
	var count := effect.takes.size()
	if count < 2 or not _last_take.has(effect):
		return randi_range(0, count - 1)
	# One fewer to pick from, skipping over the last one
	var pick := randi_range(0, count - 2)
	return pick + 1 if pick >= mini(_last_take[effect], count - 1) else pick


func _pitch_of(effect: SoundEffect) -> float:
	var semitones := randf_range(-effect.pitch_variation, effect.pitch_variation)
	if effect.follows_song:
		semitones += song_shift
	return pow(2.0, semitones / 12.0)


## The effect on the Music bus that turns it down for a moment, apart from the player's own volume
func _find_duck() -> AudioEffectAmplify:
	var bus := AudioServer.get_bus_index(AudioBuses.MUSIC)
	for i in AudioServer.get_bus_effect_count(bus) if bus >= 0 else 0:
		var found := AudioServer.get_bus_effect(bus, i) as AudioEffectAmplify
		if found != null:
			return found
	push_warning("The Music bus has no Amplify effect, so music won't make room for sounds.")
	return null
