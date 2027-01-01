@tool
class_name StoryTrial
extends RefCounted

## Sets up a run of the town for trying one thing: the player stands next to it, with what's
## asked for in the bag. “Play it here” uses it inside the tool, and “Try it in the game” for the
## real town, which reads what to try from a small file.

const PLAN_PATH := "user://story_writer/try.json"
## Written by the town once it has started, for the tool to see
const STARTED_PATH := "user://story_writer/started"
const EVENING_START := 1090.0
const AFTERNOON_START := 740.0
## For trying a place, so that anything in it can be bought
const PLENTY := 5000

var world: StoryWorld
var session: TownSession


## `is_ready` puts what's asked for in the bag and teaches the enchantments for it
func _init(new_world: StoryWorld, thing: Resource, is_ready: bool = true) -> void:
	world = new_world
	session = TownSession.new(world.town, null, 1)
	var spot := _spot_of(thing)
	var needs: StringName = thing.get(&"needs_finished")
	for mark: StringName in [needs, spot.needs_finished if spot != null else &""]:
		if mark != &"" and mark not in session.run.finished:
			session.run.finished.append(mark)
	session.travel.paths.refresh(session.run.finished)
	if spot != null:
		_stand_beside(spot)
	if thing is VisitorNeed:
		session.run.minutes = _time_for(thing)
	if thing is PlaceDefinition:
		session.run.gold = PLENTY
	if is_ready:
		for wanted in _wanted_in(thing):
			_get_ready(wanted)


## Puts something that will do in the bag, and teaches the enchantments on it
func _get_ready(wanted: WantedGoods) -> void:
	if wanted.wish != null:
		for shape in wanted.wish.wanted:
			if not session.knows(shape):
				session.run.shapes.append(shape)
	var bag := session.run.bag
	if bag.contents.any(wanted.is_met_by) and wanted.count <= 1:
		return
	var example := StoryRecipes.new(world).example_of(wanted)
	if example == null or bag.used_slots() + example.goods.slots > TownBag.SLOTS:
		return
	if example.design == null:
		bag.add(example.goods, example.count)
	else:
		bag.contents.append(example)


## Empties the bag and fills it with what the step the player is on asks for
func get_ready_for(step: QuestStep) -> void:
	session.run.bag.contents.clear()
	for choice in step.choices:
		if choice.wanted != null:
			_get_ready(choice.wanted)


## Writes down what the game should start with
static func write_plan(thing: Resource) -> bool:
	DirAccess.make_dir_recursive_absolute(PLAN_PATH.get_base_dir())
	if has_started():
		DirAccess.remove_absolute(STARTED_PATH)
	var file := FileAccess.open(PLAN_PATH, FileAccess.WRITE)
	if file == null:
		return false
	var plan := {"path": thing.resource_path}
	if thing is PlaceDefinition:
		# It has no file of its own
		plan = {"path": StoryFiles.TOWN_FOLDER.path_join(StoryFiles.TOWN_FILE), "place": thing.id}
	file.store_string(JSON.stringify(plan))
	return true


## What the game should start with, or null if nothing was written down or it's gone
static func read_plan() -> Resource:
	if not FileAccess.file_exists(PLAN_PATH):
		return null
	var plan: Variant = JSON.parse_string(FileAccess.get_file_as_string(PLAN_PATH))
	if plan is not Dictionary or not ResourceLoader.exists(plan.get("path", "")):
		return null
	var out := load(plan.path)
	if not plan.has("place"):
		return out
	for place in (out as TownDefinition).places:
		if place.id == StringName(plan.place):
			return place
	return null


static func note_started() -> void:
	DirAccess.make_dir_recursive_absolute(STARTED_PATH.get_base_dir())
	FileAccess.open(STARTED_PATH, FileAccess.WRITE)


static func has_started() -> bool:
	return FileAccess.file_exists(STARTED_PATH)


func _spot_of(thing: Resource) -> MapSpot:
	if thing is MapSpot:
		return thing
	var stalls := world.stalls_of(thing as VisitorNeed)
	return stalls[0] if not stalls.is_empty() else null


func _stand_beside(spot: MapSpot) -> void:
	var route := session.route_to(spot)
	if route != null and route.points.size() > 1:
		session.run.position = route.end()
	else:
		session.run.position = spot.position


## An hour when somebody may come, as early in the day as they do
func _time_for(visitor: VisitorNeed) -> float:
	if visitor.parts & VisitorNeed.Part.MORNING or visitor.parts == 0:
		return TownClock.START
	var is_afternoon := visitor.parts & VisitorNeed.Part.AFTERNOON > 0
	return AFTERNOON_START if is_afternoon else EVENING_START


func _wanted_in(thing: Resource) -> Array[WantedGoods]:
	var out: Array[WantedGoods] = []
	if thing is VisitorNeed and thing.wanted != null:
		out.append(thing.wanted)
	elif thing is QuestDefinition:
		for step: QuestStep in thing.steps:
			for choice in step.choices:
				if choice.wanted != null:
					out.append(choice.wanted)
	return out
