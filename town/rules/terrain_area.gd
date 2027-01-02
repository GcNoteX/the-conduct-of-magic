@tool
class_name TerrainArea
extends Resource

## One patch or strip of ground on the town map, and how slow it is to walk

enum Shape { PATCH, STRIP }

@export var display_name: String = ""
@export var shape: Shape = Shape.PATCH
## The outline of a patch, or the middle line of a strip, in map units
@export var points: PackedVector2Array = []
## How wide a strip is
@export var width: float = 40.0
## How many times longer it takes than walking on a road. Below 1 means nobody can walk here.
@export var slowness: float = 1.0
## Only walkable once this is finished (see QuestChoice.marks); empty means always
@export var needs_finished: StringName = &""
## What walking here sounds like; empty means the same as on open ground
@export var footsteps: SoundEffect


func covers(point: Vector2) -> bool:
	if shape == Shape.PATCH:
		return Geometry2D.is_point_in_polygon(point, points)
	var reach := width / 2.0
	for i in points.size() - 1:
		var near := Geometry2D.get_closest_point_to_segment(point, points[i], points[i + 1])
		if near.distance_to(point) <= reach:
			return true
	return false
