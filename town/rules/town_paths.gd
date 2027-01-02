@tool
class_name TownPaths
extends RefCounted

## Finds the quickest way across a map, around water and walls

## Minutes to walk one map unit of road
const ROAD_MINUTES := 0.02
## How far inside a square somebody is put who can't stay where they were, in map units
const INSIDE := 0.5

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


## The same point if somebody can stand there, or else the nearest one where they can
func nearest_ground(point: Vector2) -> Vector2:
	if can_stand(point):
		return point
	var middle := _cell_of(point)
	var whole := maxi(_grid.region.size.x, _grid.region.size.y)
	for reach: int in [1, 3, whole]:
		var best := Vector2.INF
		for id in _cells_around(middle, reach):
			var inside := Rect2(Vector2(id) * _terrain.cell, _grid.cell_size).grow(-INSIDE)
			var nearest := point.clamp(inside.position, inside.end)
			if nearest.distance_to(point) < best.distance_to(point):
				best = nearest
		if best.is_finite():
			return best
	return point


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


## The squares somebody can stand on, up to some squares away
func _cells_around(middle: Vector2i, reach: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var near := Rect2i(middle, Vector2i.ONE).grow(reach).intersection(_grid.region)
	for x in range(near.position.x, near.end.x):
		for y in range(near.position.y, near.end.y):
			if not _grid.is_point_solid(Vector2i(x, y)):
				out.append(Vector2i(x, y))
	return out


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
	# Every square it goes through counts, however small the corner. Otherwise somebody who stops
	# on that corner can't leave it.
	var cuts := _cuts_between(a, b)
	var total := 0.0
	for i in range(1, cuts.size()):
		var id := _cell_of(a.lerp(b, (cuts[i - 1] + cuts[i]) / 2.0))
		if not _grid.region.has_point(id) or _grid.is_point_solid(id):
			return INF
		total += _grid.get_point_weight_scale(id) * (cuts[i] - cuts[i - 1])
	return total * a.distance_to(b) * ROAD_MINUTES


## Where a straight line goes from one square to the next, from 0 at its start to 1 at its end
func _cuts_between(a: Vector2, b: Vector2) -> PackedFloat32Array:
	var out: PackedFloat32Array = [0.0, 1.0]
	for axis in 2:
		var first := minf(a[axis], b[axis]) / _terrain.cell
		var last := maxf(a[axis], b[axis]) / _terrain.cell
		for line in range(ceili(first), floori(last) + 1):
			if not is_equal_approx(a[axis], b[axis]):
				var cut := (line * _terrain.cell - a[axis]) / (b[axis] - a[axis])
				if cut > 0.0 and cut < 1.0:
					out.append(cut)
	out.sort()
	return out
