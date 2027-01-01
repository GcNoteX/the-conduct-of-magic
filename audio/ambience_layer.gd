class_name AmbienceLayer
extends Resource

## One long sound of a place, such as a river, and where and when it can be heard. AmbiencePlayer
## mixes several of them.

enum Hours { ALWAYS, DAY, NIGHT }

## Has to be imported with its loop on
@export var stream: AudioStream
@export_range(-60.0, 6.0, 0.5, "suffix:dB") var volume_db: float = -18.0
@export var hours: Hours = Hours.ALWAYS
## Where it comes from, as a point or a line on the map. Empty means everywhere.
@export var line: PackedVector2Array = []
## This close to the line it's at its loudest
@export var near: float = 80.0
## This far from the line it can't be heard any more
@export var far: float = 400.0


## How much of it is heard at a point, from 0 to 1. `darkness` is 0 in the day and 1 at night.
func level_at(point: Vector2, darkness: float) -> float:
	var out := 1.0
	if hours == Hours.DAY:
		out = 1.0 - darkness
	elif hours == Hours.NIGHT:
		out = darkness
	if not line.is_empty():
		out *= 1.0 - smoothstep(near, far, _distance_to(point))
	return out


func _distance_to(point: Vector2) -> float:
	var out := point.distance_to(line[0])
	for i in range(1, line.size()):
		var closest := Geometry2D.get_closest_point_to_segment(point, line[i - 1], line[i])
		out = minf(out, point.distance_to(closest))
	return out
