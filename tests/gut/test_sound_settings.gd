extends GutTest

## The sound part of the settings: files from before there were more buses, and going quiet
## while another window is in front

const SETTINGS := preload("res://globals/settings.gd")
const PATH := "user://test_sound_settings.cfg"


func before_each() -> void:
	DirAccess.remove_absolute(PATH)


func after_each() -> void:
	DirAccess.remove_absolute(PATH)
	Settings.load_settings()


func test_an_old_file_still_loads() -> void:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string(
		"[audio]\n\nMaster=0.8\nMusic=0.3\nSFX=0.25\n\n[display]\n\ntext_scale=1.15\n"
	)
	file.close()
	var settings := _settings()
	assert_almost_eq(settings.get_volume(AudioBuses.MUSIC), 0.3, 0.001)
	assert_almost_eq(settings.get_volume(AudioBuses.SFX), 0.25, 0.001)
	for bus: StringName in [AudioBuses.INTERFACE, AudioBuses.AMBIENCE]:
		assert_almost_eq(settings.get_volume(bus), 0.25, 0.001, "%s was part of SFX" % bus)
	assert_almost_eq(settings.get_text_scale(), 1.15, 0.001)
	assert_true(settings.music_on)
	assert_false(settings.mutes_when_unfocused)


func test_the_new_settings_are_kept() -> void:
	var settings := _settings()
	settings.set_volume(AudioBuses.AMBIENCE, 0.6)
	settings.set_volume(AudioBuses.SFX, 0.2)
	settings.music_on = false
	settings.mutes_when_unfocused = true
	settings.free()
	var loaded := _settings()
	assert_almost_eq(loaded.get_volume(AudioBuses.AMBIENCE), 0.6, 0.001)
	assert_almost_eq(loaded.get_volume(AudioBuses.INTERFACE), 1.0, 0.001)
	assert_false(loaded.music_on)
	assert_true(loaded.mutes_when_unfocused)


func test_it_goes_quiet_only_when_asked_to() -> void:
	var settings := _settings()
	settings.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await wait_seconds(0.5)
	assert_almost_eq(_master(), 0.0, 0.1, "off by default")
	settings.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	settings.mutes_when_unfocused = true
	settings.notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	await wait_seconds(0.5)
	assert_lt(_master(), -60.0)
	settings.notification(NOTIFICATION_APPLICATION_FOCUS_IN)
	await wait_seconds(0.5)
	assert_almost_eq(_master(), 0.0, 0.1)
	assert_false(AudioServer.is_bus_mute(0))


func test_master_has_a_limiter() -> void:
	var limiter := AudioServer.get_bus_effect(0, 0) as AudioEffectHardLimiter
	assert_not_null(limiter)
	assert_lt(limiter.ceiling_db, 0.0)


func _settings() -> Node:
	var out: Node = SETTINGS.new()
	out.save_path = PATH
	add_child(out)
	autofree(out)
	return out


func _master() -> float:
	return AudioServer.get_bus_volume_db(0)
