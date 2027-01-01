@tool
class_name StoryReach
extends RefCounted

## Works out which quests and places the player can get to: what has to be done first, and
## whether there is a way to walk there. Drafts count as if they were in the game.

var world: StoryWorld
## Every mark the player can set, in some order of playing
var marks: Array[StringName] = []
## The marks that only a draft sets
var draft_marks: Array[StringName] = []

var _paths: Dictionary[String, TownPaths] = {}
var _ground := ""


func _init(new_world: StoryWorld) -> void:
	refresh(new_world)


## Looks again after the story changed
func refresh(new_world: StoryWorld) -> void:
	world = new_world
	var ground := StorySnapshot.text_of(world.town.terrain)
	if ground != _ground:
		_ground = ground
		_paths.clear()
	marks = _marks_from(world.town.quests)
	var live := _marks_from(world.town.live_quests())
	draft_marks = marks.filter(func(m: StringName) -> bool: return m not in live)


## Whether something that waits for a mark can ever be there
func can_appear(needs: StringName) -> bool:
	return needs == &"" or needs in marks


func can_walk_to(point: Vector2, finished: Array[StringName]) -> bool:
	return paths_after(finished).route(world.town.start, point) != null


## Whether nobody could stand there even if the ground were cut off from the rest
func is_blocked(point: Vector2, finished: Array[StringName]) -> bool:
	return not paths_after(finished).can_stand(point)


func paths_after(finished: Array[StringName]) -> TownPaths:
	# Only marks that change the ground matter
	var used: Array[StringName] = []
	for area in world.town.terrain.areas:
		if area.needs_finished in finished and area.needs_finished not in used:
			used.append(area.needs_finished)
	var key := ",".join(used)
	if not _paths.has(key):
		_paths[key] = TownPaths.new(world.town.terrain, used)
	return _paths[key]


## Marks quests can leave, starting with the quests that are there from the beginning
func _marks_from(quests: Array[QuestDefinition]) -> Array[StringName]:
	var out: Array[StringName] = []
	var is_growing := true
	while is_growing:
		is_growing = false
		for quest in quests:
			if not quest.is_there(out):
				continue
			for mark in StoryMarks.set_by(quest):
				if mark not in out:
					out.append(mark)
					is_growing = true
	return out
