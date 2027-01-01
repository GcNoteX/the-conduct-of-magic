extends GutTest

## Sound effects: when they are skipped, how many overlap, which take is picked, and how the
## music makes room

const SOUND_PLAYER := preload("res://globals/sound_player.gd")
const STEP := 0.02

var _player: Node


func before_each() -> void:
	_player = SOUND_PLAYER.new()
	add_child_autofree(_player)
	# Time only moves when a test says so
	_player.set_process(false)
	# Another test may have left the music turned down
	_player._duck.volume_db = 0.0


func test_a_sound_rests_before_it_can_be_heard_again() -> void:
	var effect := _effect(1)
	effect.cooldown = 0.1
	assert_true(_player.play(effect))
	assert_false(_player.play(effect), "asked again at once")
	_player._process(0.06)
	assert_false(_player.play(effect), "asked again too soon")
	assert_true(_player.play(_effect(1)), "another sound doesn't have to wait")
	_player._process(0.06)
	assert_true(_player.play(effect))


func test_the_oldest_gives_way_when_there_are_too_many() -> void:
	var effect := _effect(1)
	effect.cooldown = 0.0
	effect.most_at_once = 2
	for i in 5:
		_player.play(effect)
		_player._process(STEP)
		assert_lte(_player.count_of(effect), 2)
	assert_eq(_player.count_of(effect), 2)
	var fading: Array = _player._voices.filter(
		func(v: FadingPlayer) -> bool: return v.playing and v.target == 0.0
	)
	assert_eq(fading.size(), 3, "the others fade out instead of stopping short")


func test_many_sounds_at_once_never_need_more_voices() -> void:
	for i in 100:
		assert_true(_player.play(_effect(1)))
	assert_eq(
		_player.get_children().filter(func(n: Node) -> bool: return n is FadingPlayer).size(),
		SOUND_PLAYER.VOICES
	)


func test_the_same_take_is_never_heard_twice_in_a_row() -> void:
	for count: int in [2, 3, 5]:
		var effect := _effect(count)
		effect.cooldown = 0.0
		var heard: Dictionary[int, int] = {}
		var last := -1
		for i in 200:
			_player.play(effect)
			var take: int = _player._last_take[effect]
			assert_ne(take, last)
			last = take
			heard[take] = heard.get(take, 0) + 1
		assert_eq(heard.size(), count, "every take is heard")


func test_a_take_can_be_asked_for_and_stays_on_the_scale() -> void:
	var effect := _effect(3)
	effect.cooldown = 0.0
	for asked: Array in [[0, 0], [2, 2], [9, 2]]:
		_player.play(effect, asked[0])
		assert_eq(_player._last_take[effect], asked[1])


func test_a_sound_without_takes_does_nothing() -> void:
	assert_false(_player.play(SoundEffect.new()))
	assert_false(_player.play(null))


func test_variation_stays_within_its_limits() -> void:
	var effect := _effect(1)
	effect.cooldown = 0.0
	effect.volume_db = -20.0
	effect.volume_variation_db = 2.0
	effect.pitch_variation = 1.0
	effect.most_at_once = 1
	for i in 50:
		_player.play(effect)
		var voice: FadingPlayer = _player._voices_of(effect)[0]
		assert_between(voice.volume_db, -22.01, -17.99)
		assert_between(voice.pitch_scale, 0.943, 1.06)


func test_only_sounds_with_notes_follow_the_song() -> void:
	_player.song_shift = 12
	var plain := _effect(1)
	var tuned := _effect(1)
	tuned.follows_song = true
	_player.play(plain)
	_player.play(tuned)
	assert_almost_eq(_player._voices_of(plain)[0].pitch_scale, 1.0, 0.001)
	assert_almost_eq(_player._voices_of(tuned)[0].pitch_scale, 2.0, 0.001)


func test_music_makes_room_smoothly_and_comes_back() -> void:
	var effect := _effect(1)
	effect.ducks_music_db = 4.0
	var duck: AudioEffectAmplify = _player._duck
	assert_not_null(duck, "the Music bus has something to turn it down with")
	assert_almost_eq(duck.volume_db, 0.0, 0.01)
	_player.play(effect)
	var before := duck.volume_db
	for i in 30:
		_player._process(STEP)
		assert_lt(absf(duck.volume_db - before), 0.5, "no jump")
		before = duck.volume_db
	assert_almost_eq(duck.volume_db, -4.0, 0.01)
	_player.stop(effect, 0.0)
	for i in 100:
		_player._process(STEP)
	assert_almost_eq(duck.volume_db, 0.0, 0.01)


func test_every_sound_in_the_game_is_ready_to_play() -> void:
	var folder := "res://audio/effects/"
	var found := 0
	for file in ResourceLoader.list_directory(folder):
		if not file.ends_with(".tres"):
			continue
		found += 1
		var effect: SoundEffect = load(folder + file)
		assert_false(effect.takes.is_empty(), file)
		assert_false(effect.takes.has(null), file)
		assert_ne(AudioServer.get_bus_index(effect.bus), -1, file)
		assert_lte(effect.volume_db, -8.0, "%s is too loud" % file)
		for take in effect.takes:
			_check_wave(take as AudioStreamWAV, file)
	assert_gt(found, 25)


## Starts and ends in silence and never comes near the top, so it can't click or crackle
func _check_wave(wave: AudioStreamWAV, file: String) -> void:
	if wave == null:
		return
	assert_eq(wave.format, AudioStreamWAV.FORMAT_16_BITS, file)
	var data := wave.data
	var highest := 0
	for i in range(0, data.size() - 1, 2):
		highest = maxi(highest, absi(data.decode_s16(i)))
	assert_lt(highest, 17500, "%s peaks too high" % file)
	assert_lt(absi(data.decode_s16(0)), 130, "%s starts with a click" % file)
	assert_lt(absi(data.decode_s16(data.size() - 2)), 130, "%s ends with a click" % file)


## A sound of two seconds of nothing
func _effect(takes: int) -> SoundEffect:
	var out := SoundEffect.new()
	for i in takes:
		var wave := AudioStreamWAV.new()
		wave.format = AudioStreamWAV.FORMAT_16_BITS
		wave.mix_rate = 44100
		var data := PackedByteArray()
		data.resize(44100 * 4)
		wave.data = data
		out.takes.append(wave)
	return out
