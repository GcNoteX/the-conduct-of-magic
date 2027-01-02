class_name FadingPlayer
extends AudioStreamPlayer

## Plays something that can be faded up or down at any moment, even halfway through another
## fade, without a jump in loudness. It stops by itself once it has faded out.

## Loudness treated as silence, since decibels can't reach zero
const SILENT := 0.0001
## After a hitch a fade goes on from where it was instead of jumping ahead
const LONGEST_STEP := 0.05

## How loud it is when it isn't faded
var full_db := 0.0:
	set(value):
		full_db = value
		_show_level()
## How far it is faded in, from 0 to 1
var level := 1.0:
	set(value):
		level = clampf(value, 0.0, 1.0)
		_show_level()
## Where the fade is going, from 0 to 1
var target := 1.0

## How much of the whole way it goes each second
var _speed := 1.0


func _process(delta: float) -> void:
	if level == target:
		return
	level = move_toward(level, target, minf(delta, LONGEST_STEP) * _speed)
	if level <= 0.0:
		stop()


## Fades to a level. `seconds` is for the whole way from silence to full, so a part of the way
## takes a part of the time.
func fade_to(new_target: float, seconds: float) -> void:
	target = clampf(new_target, 0.0, 1.0)
	if seconds > 0.0:
		_speed = 1.0 / seconds
		return
	level = target
	if level <= 0.0:
		stop()


## A sine curve, so two different sounds fading into each other stay equally loud all the way
func _show_level() -> void:
	volume_db = full_db + linear_to_db(maxf(sin(level * PI / 2.0), SILENT))
