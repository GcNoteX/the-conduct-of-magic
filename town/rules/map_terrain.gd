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
## Later ones lie on top of earlier ones
@export var areas: Array[TerrainArea] = []


## How slow a point is to walk, or 0 if nobody can
func slowness_at(point: Vector2, finished: Array[StringName]) -> float:
	if not Rect2(Vector2.ZERO, size).grow(-border).has_point(point):
		return 0.0
	for i in range(areas.size() - 1, -1, -1):
		var area := areas[i]
		if area.needs_finished != &"" and area.needs_finished not in finished:
			continue
		if area.covers(point):
			return area.slowness if area.slowness >= 1.0 else 0.0
	return open_slowness
