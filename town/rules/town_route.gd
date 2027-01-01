@tool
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


## The same way, but stopping a distance before its end
func cut_short(distance: float) -> TownRoute:
	var out := TownRoute.new()
	out.points = points.duplicate()
	out.minutes = minutes.duplicate()
	var left := distance
	while out.points.size() > 2 and out.points[-1].distance_to(out.points[-2]) <= left:
		left -= out.points[-1].distance_to(out.points[-2])
		out.points.remove_at(out.points.size() - 1)
		out.minutes.remove_at(out.minutes.size() - 1)
	var last := out.points[-2].distance_to(out.points[-1])
	var part := clampf(1.0 - left / last, 0.0, 1.0) if last > 0.0 else 0.0
	out.points[-1] = out.points[-2].lerp(out.points[-1], part)
	out.minutes[-1] = lerpf(out.minutes[-2], out.minutes[-1], part)
	return out


## The points still ahead after walking for a while, starting with where you are
func ahead(time: float) -> PackedVector2Array:
	var out: PackedVector2Array = [at(time)]
	for i in points.size():
		if minutes[i] > time:
			out.append(points[i])
	return out
