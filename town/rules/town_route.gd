class_name TownRoute
extends RefCounted

## A way to walk from one place to another, and how far along each point of it is

var points: PackedVector2Array = []
## Minutes of walking to reach each point
var minutes: PackedFloat32Array = []


func total_minutes() -> float:
	return minutes[-1] if not minutes.is_empty() else 0.0


func end() -> Vector2:
	return points[-1]


## Where you are after walking for a while
func at(time: float) -> Vector2:
	for i in range(1, points.size()):
		if time < minutes[i]:
			var part := (time - minutes[i - 1]) / (minutes[i] - minutes[i - 1])
			return points[i - 1].lerp(points[i], maxf(part, 0.0))
	return points[-1]


## The points still ahead after walking for a while, starting with where you are
func ahead(time: float) -> PackedVector2Array:
	var out: PackedVector2Array = [at(time)]
	for i in points.size():
		if minutes[i] > time:
			out.append(points[i])
	return out
