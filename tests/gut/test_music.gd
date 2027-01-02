extends GutTest

## Music: fades that can be interrupted, skipping quickly, and going on where it left off

const SONGS: Array[AudioStream] = [
	preload("res://audio/music/exploration.ogg"),
	preload("res://audio/music/the_bards_tale.ogg"),
	preload("res://audio/music/the_old_tower_inn.ogg"),
	preload("res://audio/music/enchanted_journey.ogg"),
	preload("res://audio/music/ascending_the_vale.ogg"),
]
const STEP := 0.02

var _saved_path := ""
var _was_on := true
var _tracks: Dictionary[AudioStream, MusicTrack] = {}


func before_each() -> void:
	_saved_path = Settings.save_path
	_was_on = Settings.music_on
	Settings.save_path = "user://test_music_settings.cfg"
	Settings.music_on = true
	MusicPlaylist._last_track = null


func after_each() -> void:
	Settings.music_on = _was_on
	DirAccess.remove_absolute(Settings.save_path)
	Settings.save_path = _saved_path
	MusicPlaylist._last_track = null


func test_changing_track_never_jumps_in_loudness() -> void:
	var player := _player()
	player.play(SONGS[0])
	_let_pass(player, 0.7)
	player.play(SONGS[1])
	_let_pass(player, 0.3)
	player.play(SONGS[2])
	_let_pass(player, 2.0)
	assert_eq(_playing(player), [SONGS[2]], "only the last one is left")
	assert_almost_eq(player._current.volume_db, player.volume_db, 0.01)


func test_going_back_brings_up_the_one_that_was_fading() -> void:
	var player := _player()
	player.play(SONGS[0])
	_let_pass(player, 2.0)
	var voice := player._current
	player.play(null)
	_let_pass(player, 0.5)
	assert_between(voice.level, 0.1, 0.9)
	player.play(SONGS[0])
	assert_eq(player._current, voice, "the same one comes back, so it doesn't play twice")
	_let_pass(player, 2.0)
	assert_eq(_playing(player), [SONGS[0]])


func test_skipping_quickly_leaves_one_song() -> void:
	var player := _player()
	for i in 23:
		player.play(SONGS[i % SONGS.size()])
		_let_pass(player, 0.04)
		assert_lte(_playing(player).size(), MusicPlayer.MOST_VOICES)
	_let_pass(player, 2.0)
	assert_eq(_playing(player), [SONGS[22 % SONGS.size()]])


func test_two_songs_fading_into_each_other_stay_as_loud() -> void:
	var player := _player()
	player.play(SONGS[0])
	_let_pass(player, 2.0)
	player.play(SONGS[1])
	for i in 40:
		_let_pass(player, 0.03)
		var power := 0.0
		for voice in player._voices:
			if voice.playing:
				power += db_to_linear(voice.volume_db - player.volume_db) ** 2
		assert_almost_eq(power, 1.0, 0.02)


func test_music_goes_on_where_it_was() -> void:
	var playlist := _playlist()
	playlist._player._current.seek(40.0)
	await wait_process_frames(3)
	playlist.set_on(false)
	assert_null(playlist._player.current_stream())
	_let_pass(playlist._player, 2.0)
	assert_eq(_playing(playlist._player), [])
	playlist.set_on(true)
	assert_almost_eq(playlist._player.position(), 40.0, 1.0)


func test_coming_back_to_the_town_goes_on_with_the_same_song() -> void:
	var first := _playlist()
	first.skip()
	var song := first.current()
	first._player._current.seek(30.0)
	await wait_process_frames(3)
	first.free()
	var second := _playlist()
	assert_eq(second.current(), song)
	assert_almost_eq(second._player.position(), 30.0, 1.5)


func test_turning_it_off_is_remembered() -> void:
	var first := _playlist()
	first.toggle()
	assert_false(Settings.music_on)
	first.free()
	var second := _playlist()
	assert_false(second.is_on())
	assert_null(second._player.current_stream())
	second.skip()
	assert_null(second._player.current_stream(), "skipping doesn't turn it on")
	second.toggle()
	assert_eq(second._player.current_stream(), second.current().stream)


func test_off_and_on_between_songs_goes_to_the_next_one() -> void:
	var playlist := _playlist()
	var ended := playlist.current()
	playlist._player.finished.emit()
	playlist.set_on(false)
	playlist.set_on(true)
	assert_ne(playlist.current(), ended)
	assert_eq(playlist._player.current_stream(), playlist.current().stream)
	assert_true(playlist._pause.is_stopped())


func _player() -> MusicPlayer:
	var out := MusicPlayer.new()
	out.fade_seconds = 1.0
	out.fade_in_seconds = 1.0
	add_child_autofree(out)
	return out


func _playlist() -> MusicPlaylist:
	var out := MusicPlaylist.new()
	for song in SONGS:
		var track := MusicTrack.new()
		track.stream = song
		# The same songs are the same tracks the next time
		track = _tracks.get_or_add(song, track)
		out.tracks.append(track)
	add_child(out)
	autofree(out)
	return out


## Moves the fades along, checking that nothing jumps
func _let_pass(player: MusicPlayer, seconds: float) -> void:
	for i in roundi(seconds / STEP):
		for voice in player._voices:
			var before := db_to_linear(voice.volume_db)
			voice._process(STEP)
			assert_lt(absf(db_to_linear(voice.volume_db) - before), 0.02)


func _playing(player: MusicPlayer) -> Array:
	return (
		player
		. _voices
		. filter(func(v: FadingPlayer) -> bool: return v.playing)
		. map(func(v: FadingPlayer) -> AudioStream: return v.stream)
	)
