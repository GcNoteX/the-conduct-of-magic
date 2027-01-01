@tool
class_name StoryFields
extends RefCounted

## Every field the story tool shows, by the class it's in. To add one for a new property, add a
## line here. A property that isn't listed shows up by itself under “More”, with a plain field for
## its type, so nothing new is ever out of reach.

## Properties the tool shows in some way of its own, so they aren't listed under “More”
const SHOWN_ELSEWHERE: Dictionary[StringName, Array] = {
	&"QuestDefinition": [&"steps", &"is_draft", &"title"],
	&"QuestStep": [&"choices"],
	&"PlaceDefinition": [&"stock", &"lessons", &"house_price", &"has_beds", &"has_rumours"],
	&"StallSpot": [&"visitors", &"backdrop"],
	&"MapPatch": [&"area"],
	&"TerrainArea": [&"shape", &"points", &"width", &"slowness", &"display_name"],
}


static func of(thing: Resource) -> Array[StoryField]:
	match class_of(thing):
		&"QuestDefinition":
			return _quest()
		&"QuestStep":
			return [
				StoryField.new(&"words", StoryField.Kind.TEXT, "They say", "What the person says…"),
				StoryField.new(
					&"task",
					StoryField.Kind.LINE,
					"In the player’s list",
					"What the player has to do, in one line"
				),
			]
		&"QuestChoice":
			return _choice()
		&"VisitorNeed":
			return _visitor()
		&"PersonDefinition":
			return _person()
	return _map_thing(thing)


## Plain fields for properties nobody has listed yet
static func more(thing: Resource) -> Array[StoryField]:
	var known: Array[StringName] = []
	for field in of(thing):
		known.append(field.property)
	known.append_array(SHOWN_ELSEWHERE.get(class_of(thing), []))
	var out: Array[StoryField] = []
	for property in thing.get_property_list():
		var name := StringName(property.name)
		if name not in StorySnapshot.stored_properties(thing) or name in known:
			continue
		var kind := _plain_kind(property)
		if kind >= 0:
			out.append(StoryField.new(name, kind, StoryMarks.words_of(name)))
	return out


static func class_of(thing: Object) -> StringName:
	var script: Script = thing.get_script()
	return script.get_global_name() if script != null else &""


static func _plain_kind(property: Dictionary) -> int:
	match int(property.type):
		TYPE_STRING:
			return (
				StoryField.Kind.TEXT
				if property.hint == PROPERTY_HINT_MULTILINE_TEXT
				else StoryField.Kind.LINE
			)
		TYPE_STRING_NAME:
			return (
				StoryField.Kind.MARK if property.name in StoryMarks.WAITING else StoryField.Kind.ID
			)
		TYPE_INT, TYPE_FLOAT:
			return StoryField.Kind.NUMBER
		TYPE_BOOL:
			return StoryField.Kind.SWITCH
		TYPE_OBJECT:
			match String(property.class_name):
				"PersonDefinition":
					return StoryField.Kind.PERSON
				"Texture2D":
					return StoryField.Kind.PICTURE
				"EnchantmentShape":
					return StoryField.Kind.SHAPE
				"WantedGoods":
					return StoryField.Kind.WANTED
	return -1


static func _quest() -> Array[StoryField]:
	return [
		StoryField.new(&"person", StoryField.Kind.PERSON, "Who"),
		StoryField.new(&"position", StoryField.Kind.PLACE, "Where"),
		StoryField.new(&"needs_finished", StoryField.Kind.MARK, "Appears", "From the start"),
		StoryField.new(
			&"rumour",
			StoryField.Kind.TEXT,
			"What people in town say about it",
			"The rumour the player hears at the inn before meeting them…"
		),
		StoryField.new(
			&"id", StoryField.Kind.ID, "Id", "Saved games know it by this, so leave it alone"
		),
	]


static func _choice() -> Array[StoryField]:
	return [
		StoryField.new(&"label", StoryField.Kind.LINE, "The button says", "Give him…"),
		StoryField.new(
			&"wanted", StoryField.Kind.WANTED, "They want", "Nothing. The player only answers"
		),
		StoryField.new(
			&"thanks", StoryField.Kind.TEXT, "They answer", "What the person says afterwards…"
		),
		StoryField.new(
			&"news", StoryField.Kind.TEXT, "What changed", "Told plainly to the player…"
		),
		StoryField.new(&"lore", StoryField.Kind.TEXT, "What the player learns", "About the world…"),
		StoryField.new(&"pay", StoryField.Kind.NUMBER, "Gold"),
		StoryField.new(&"teaches", StoryField.Kind.SHAPE, "Teaches", "Nothing"),
		StoryField.new(
			&"marks", StoryField.Kind.MARKS, "Done for good", "Nothing changes in the world"
		),
	]


static func _visitor() -> Array[StoryField]:
	return [
		StoryField.new(&"person", StoryField.Kind.PERSON, "Who"),
		StoryField.new(
			&"words", StoryField.Kind.TEXT, "They say", "What they need, in their own words…"
		),
		StoryField.new(&"wanted", StoryField.Kind.WANTED, "What would do", "Nothing yet"),
		StoryField.new(
			&"hint",
			StoryField.Kind.TEXT,
			"When offered the right item that does the wrong thing",
			"A hint about what they need…"
		),
		StoryField.new(&"thanks", StoryField.Kind.TEXT, "When they buy it", "Their thanks…"),
		StoryField.new(&"stalls", StoryField.Kind.STALLS, "Comes to"),
		StoryField.new(&"parts", StoryField.Kind.PARTS, "Time of day"),
		StoryField.new(&"needs_finished", StoryField.Kind.MARK, "Comes", "From the start"),
		StoryField.new(&"tip", StoryField.Kind.NUMBER, "Pays this much more, in percent"),
		StoryField.new(
			&"id", StoryField.Kind.ID, "Id", "Saved games know it by this, so leave it alone"
		),
	]


static func _person() -> Array[StoryField]:
	return [
		StoryField.new(&"display_name", StoryField.Kind.LINE, "Name", "Their name"),
		StoryField.new(&"calling", StoryField.Kind.LINE, "What they do", "Guard at the north gate"),
		(
			StoryField
			. new(&"portrait", StoryField.Kind.PICTURE, "Portrait, for talking", "No picture")
			. with_prefix("portrait_")
		),
		(
			StoryField
			. new(&"face", StoryField.Kind.PICTURE, "Face, for the map", "No picture")
			. with_prefix("face_")
		),
		(
			StoryField
			. new(&"figure", StoryField.Kind.PICTURE, "Cut out, for the stall", "No picture")
			. with_prefix("figure_")
		),
		StoryField.new(
			&"id", StoryField.Kind.ID, "Id", "Saved games know it by this, so leave it alone"
		),
	]


## What can be changed about things on the map, next to the map itself
static func _map_thing(thing: Resource) -> Array[StoryField]:
	match class_of(thing):
		&"PlaceDefinition":
			return [
				StoryField.new(&"display_name", StoryField.Kind.LINE, "Name", "What it’s called"),
				StoryField.new(&"keeper", StoryField.Kind.PERSON, "Who keeps it"),
				StoryField.new(
					&"greeting", StoryField.Kind.TEXT, "They say", "What they say on coming in…"
				),
				StoryField.new(
					&"needs_finished", StoryField.Kind.MARK, "Appears", "From the start"
				),
				StoryField.new(&"id", StoryField.Kind.ID, "Id", "Saved games know it by this"),
				StoryField.new(&"position", StoryField.Kind.PLACE, "Where"),
			]
		&"StallSpot":
			return [
				StoryField.new(&"display_name", StoryField.Kind.LINE, "Name", "What it’s called"),
				StoryField.new(&"id", StoryField.Kind.ID, "Id", "Saved games know it by this"),
				StoryField.new(&"position", StoryField.Kind.PLACE, "Where"),
				StoryField.new(
					&"needs_finished", StoryField.Kind.MARK, "Appears", "From the start"
				),
			]
		&"MapPatch":
			return [
				StoryField.new(
					&"display_name", StoryField.Kind.LINE, "Name", "Only you see this, in this tool"
				),
				StoryField.new(&"texture", StoryField.Kind.PICTURE, "Which one", "No picture"),
				StoryField.new(&"from_finished", StoryField.Kind.MARK, "Appears", "From the start"),
				StoryField.new(&"until_finished", StoryField.Kind.MARK, "Disappears", "Never"),
			]
		&"TerrainArea":
			return [
				StoryField.new(&"needs_finished", StoryField.Kind.MARK, "Can be walked", "Always")
			]
	return []
