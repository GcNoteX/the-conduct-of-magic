@tool
class_name TownTravel
extends RefCounted

## Walking across the map, the energy it takes, and getting it back by resting

signal changed
## Walking or resting took this many minutes
signal time_passed(minutes: float)
signal walk_ended
## Too tired to walk any further
signal ran_out_of_energy

const FULL_ENERGY := 100.0
## Hours of walking a full bar of energy lasts
const WALKING_HOURS := 24.0
## Hours to go from empty to full in a bed
const BED_HOURS := 7.0
## How much slower resting anywhere else is
const OUTDOOR_REST := 0.5

var run: TownRun
var paths: TownPaths
## The way being walked, or null
var route: TownRoute
## Minutes walked along it so far
var walked: float = 0.0


func _init(new_run: TownRun, terrain: MapTerrain) -> void:
	run = new_run
	paths = TownPaths.new(terrain, run.finished)
	# An older save may have stopped where nobody can walk
	run.position = paths.nearest_ground(run.position)


func can_reach(point: Vector2) -> bool:
	return paths.can_stand(point)


func plan_route(to: Vector2) -> TownRoute:
	return paths.route(run.position, to)


func energy_for(walking_minutes: float) -> float:
	return walking_minutes * FULL_ENERGY / (WALKING_HOURS * TownClock.HOUR)


## Minutes the player can still walk before needing a rest
func walking_left() -> float:
	return run.energy / energy_for(1.0)


func start_walking(new_route: TownRoute) -> void:
	route = new_route
	walked = 0.0
	changed.emit()


func stop_walking() -> void:
	route = null
	changed.emit()


func is_walking() -> bool:
	return route != null


func walk(minutes: float) -> void:
	var step := minf(minf(minutes, route.total_minutes() - walked), walking_left())
	walked += step
	run.position = paths.nearest_ground(route.at(walked))
	run.energy = maxf(run.energy - energy_for(step), 0.0)
	var arrived := walked >= route.total_minutes() - 0.001
	if arrived:
		run.position = route.end()
	if arrived or walking_left() < 0.01:
		route = null
	time_passed.emit(step)
	if arrived:
		walk_ended.emit()
	elif route == null:
		run.energy = 0.0
		ran_out_of_energy.emit()


func energy_after_rest(minutes: float, in_bed: bool) -> float:
	var rate := FULL_ENERGY / (BED_HOURS * TownClock.HOUR) * (1.0 if in_bed else OUTDOOR_REST)
	return minf(run.energy + minutes * rate, FULL_ENERGY)


func minutes_to_full(in_bed: bool) -> float:
	var missing := (FULL_ENERGY - run.energy) / FULL_ENERGY
	return missing * BED_HOURS * TownClock.HOUR / (1.0 if in_bed else OUTDOOR_REST)


func rest(minutes: float, in_bed: bool) -> void:
	run.energy = energy_after_rest(minutes, in_bed)
	time_passed.emit(minutes)
