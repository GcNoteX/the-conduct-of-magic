@tool
class_name TownPaths
extends RefCounted

## Finds the quickest way across a map, around water and walls

## Minutes to walk one map unit of road
const ROAD_MINUTES := 0.02

var _terrain: MapTerrain
var _grid := AStarGrid2D.new()


func _init(terrain: MapTerrain, finished: Array[StringName]) -> void:
	_terrain = terrain
	_grid.region = Rect2i(Vector2i.ZERO, Vector2i((terrain.size / terrain.cell).ceil()))
	_grid.cell_size = Vector2.ONE * terrain.cell
	_grid.offset = _grid.cell_size / 2.0
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	refresh(finished)


## Works out the ground again, after something like a bridge opens
func refresh(finished: Array[StringName]) -> void:
	for x in _grid.region.size.x:
		for y in _grid.region.size.y:
			var id := Vector2i(x, y)
			var slowness := _terrain.slowness_at(_grid.get_point_position(id), finished)
			_grid.set_point_solid(id, slowness < 1.0)
			_grid.set_point_weight_scale(id, maxf(slowness, 1.0))


func can_stand(point: Vector2) -> bool:
	var id := _cell_of(point)
	return _grid.region.has_point(id) and not _grid.is_point_solid(id)


## The quickest way, or null if there is none
func route(from: Vector2, to: Vector2) -> TownRoute:
	if not can_stand(from) or not can_stand(to):
		return null
	var path := _grid.get_point_path(_cell_of(from), _cell_of(to))
	if path.is_empty():
		return null
	if path.size() == 1:
		path.append(path[0])
	path[0] = from
	path[-1] = to
	return _measured(_straightened(path))


## Straight from one point to another, or null if something is in the way
func straight(from: Vector2, to: Vector2) -> TownRoute:
	if not can_stand(to) or _minutes_between(from, to) == INF:
		return null
	return _measured([from, to])


func _cell_of(point: Vector2) -> Vector2i:
	return Vector2i((point / _terrain.cell).floor())


## Cuts corners wherever walking straight is just as quick
func _straightened(path: PackedVector2Array) -> PackedVector2Array:
	var along: PackedFloat32Array = [0.0]
	for i in range(1, path.size()):
		along.append(along[i - 1] + _minutes_between(path[i - 1], path[i]))
	var out: PackedVector2Array = [path[0]]
	var at := 0
	while at < path.size() - 1:
		var next := at + 1
		for i in range(path.size() - 1, at + 1, -1):
			var straight := _minutes_between(path[at], path[i])
			if straight <= along[i] - along[at] + 0.01:
				next = i
				break
		out.append(path[next])
		at = next
	return out


func _measured(path: PackedVector2Array) -> TownRoute:
	var out := TownRoute.new()
	out.points = path
	out.minutes = [0.0]
	for i in range(1, path.size()):
		out.minutes.append(out.minutes[i - 1] + _minutes_between(path[i - 1], path[i]))
	return out


## Minutes to walk straight from one point to another, or INF if something is in the way
func _minutes_between(a: Vector2, b: Vector2) -> float:
	var steps := maxi(ceili(a.distance_to(b) / (_terrain.cell / 3.0)), 1)
	var total := 0.0
	for i in steps:
		var id := _cell_of(a.lerp(b, (i + 0.5) / steps))
		if _grid.is_point_solid(id):
			return INF
		total += _grid.get_point_weight_scale(id)
	return total / steps * a.distance_to(b) * ROAD_MINUTES
