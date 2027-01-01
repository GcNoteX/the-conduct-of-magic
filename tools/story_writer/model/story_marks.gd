@tool
class_name StoryMarks
extends RefCounted

## Marks are what choices leave behind for good, such as “bridge” once it's mended. This finds who
## sets each one and everything in the world that waits for it.

## Properties that make something wait for a mark, on whatever has them
const WAITING: Array[StringName] = [&"needs_finished", &"from_finished", &"until_finished"]


## One thing that waits for a mark
class Effect:
	extends RefCounted
	var thing: Resource
	var property: StringName
	var mark: StringName

	func _init(new_thing: Resource, new_property: StringName, new_mark: StringName) -> void:
		thing = new_thing
		property = new_property
		mark = new_mark

	## What happens to it, told plainly
	func describe() -> String:
		var title := StoryWorld.title_of(thing)
		if thing is MapSpot:
			return "%s: %s" % [_new_spot(), title]
		if thing is VisitorNeed:
			var who: String = thing.person.display_name if thing.person != null else "Somebody"
			return "%s can come: “%s”" % [who, title]
		if thing is TerrainArea:
			return "People can walk here: %s" % title
		if property == &"until_finished":
			return "Gone from the map: %s" % title
		return "New on the map: %s" % title

	func _new_spot() -> String:
		if thing is QuestDefinition:
			return "New quest"
		return "New place" if thing is PlaceDefinition else "New stall"


## Every mark that is set or waited for, in the order they come up
static func all(world: StoryWorld) -> Array[StringName]:
	var out: Array[StringName] = []
	for quest in world.town.quests:
		for mark in set_by(quest):
			if mark not in out:
				out.append(mark)
	for effect in effects(world):
		if effect.mark not in out:
			out.append(effect.mark)
	return out


## The marks any answer in a quest can leave
static func set_by(quest: QuestDefinition) -> Array[StringName]:
	var out: Array[StringName] = []
	for step in quest.steps:
		for choice in step.choices:
			for mark in choice.marks:
				if mark not in out:
					out.append(mark)
	return out


## The quests that can leave a mark
static func setters(world: StoryWorld, mark: StringName) -> Array[QuestDefinition]:
	return world.town.quests.filter(func(q: QuestDefinition) -> bool: return mark in set_by(q))


## Everything that waits for any mark, or for one of them if `mark` is given
static func effects(world: StoryWorld, mark: StringName = &"") -> Array[Effect]:
	var out: Array[Effect] = []
	var things: Array[Resource] = []
	things.append_array(world.town.patches)
	things.append_array(world.town.terrain.areas)
	things.append_array(world.spots())
	things.append_array(world.visitors)
	for thing in things:
		for property in WAITING:
			var waits_for: Variant = thing.get(property)
			if waits_for is StringName and waits_for != &"" and mark in [&"", waits_for]:
				out.append(Effect.new(thing, property, waits_for))
	return out


## Calls a mark something else everywhere, as one thing to undo
static func rename(document: StoryDocument, from: StringName, to: StringName) -> void:
	document.begin("Rename mark")
	for quest in document.world.town.quests:
		for step in quest.steps:
			for choice in step.choices:
				if from in choice.marks:
					var list: Array[StringName] = []
					for mark in choice.marks:
						var new_mark := to if mark == from else mark
						if new_mark not in list:
							list.append(new_mark)
					document.set_value(choice, &"marks", list)
	for effect in effects(document.world, from):
		document.set_value(effect.thing, effect.property, to)
	document.end()


## A mark or id as words: &"farms_helped" is "Farms helped"
static func words_of(id: StringName) -> String:
	var out := String(id).replace("_", " ").strip_edges()
	return out[0].to_upper() + out.substr(1) if not out.is_empty() else ""


## Words as a mark or id: "The farms are helped!" is &"the_farms_are_helped"
static func id_from(words: String) -> StringName:
	var out := ""
	for letter in words.to_lower().replace("’", "").replace("'", ""):
		if (letter >= "a" and letter <= "z") or (letter >= "0" and letter <= "9"):
			out += letter
		elif not out.is_empty() and not out.ends_with("_"):
			out += "_"
	return StringName(out.left(40).trim_suffix("_"))
