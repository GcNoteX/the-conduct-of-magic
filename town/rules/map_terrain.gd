@tool
class_name MapTerrain
extends Resource

## The ground of a map: where it is slow, fast or blocked

@export var size: Vector2 = Vector2(2100, 1800)
## Walking is worked out on squares this big
@export var cell: float = 30.0
## How close to the edge people can walk
@export var border: float = 75.0
@export var open_slowness: float = 1.5
## What walking sounds like wherever no area says otherwise
@export var open_footsteps: SoundEffect
## Later ones lie on top of earlier ones
@export var areas: Array[TerrainArea] = []


## How slow a point is to walk, or 0 if nobody can
func slowness_at(point: Vector2, finished: Array[StringName]) -> float:
	if not Rect2(Vector2.ZERO, size).grow(-border).has_point(point):
		return 0.0
	var area := area_at(point, finished)
	if area == null:
		return open_slowness
	return area.slowness if area.slowness >= 1.0 else 0.0


## The area on top at a point, or null for open ground
func area_at(point: Vector2, finished: Array[StringName]) -> TerrainArea:
	for i in range(areas.size() - 1, -1, -1):
		var area := areas[i]
		if area.needs_finished != &"" and area.needs_finished not in finished:
			continue
		if area.covers(point):
			return area
	return null


## What walking over a point sounds like
func footsteps_at(point: Vector2, finished: Array[StringName]) -> SoundEffect:
	var area := area_at(point, finished)
	return area.footsteps if area != null and area.footsteps != null else open_footsteps
