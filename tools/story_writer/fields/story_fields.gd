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
	&"PlaceDefinition": [&"house_price", &"owned_name", &"owned_greeting"],
	&"StallSpot": [&"visitors"],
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
		&"GoodsDefinition":
			return _goods()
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


static func _goods() -> Array[StoryField]:
	return [
		StoryField.new(&"display_name", StoryField.Kind.LINE, "Name", "Iron ring").needed(),
		StoryField.new(&"icon", StoryField.Kind.ICON, "Picture", "No picture"),
		StoryField.new(&"worth", StoryField.Kind.NUMBER, "What people pay before enchanting"),
		StoryField.new(&"slots", StoryField.Kind.NUMBER, "Slots in the bag").within(1, 4),
		StoryField.new(&"stack", StoryField.Kind.NUMBER, "How many in a stack").within(1, 20),
		StoryField.new(&"kind", StoryField.Kind.CHOICE, "What it is"),
		StoryField.new(&"essence", StoryField.Kind.CHOICE, "Made of, for enchanting"),
		StoryField.new(&"reagent", StoryField.Kind.CHOICE, "Works as a reagent"),
		StoryField.new(
			&"id", StoryField.Kind.ID, "Id", "Saved games know it by this, so leave it alone"
		),
	]


static func _place(place: PlaceDefinition) -> Array[StoryField]:
	var out: Array[StoryField] = [
		StoryField.new(&"display_name", StoryField.Kind.LINE, "Name", "What it’s called"),
		StoryField.new(&"keeper", StoryField.Kind.PERSON, "Who keeps it"),
		StoryField.new(
			&"greeting", StoryField.Kind.TEXT, "They say", "What they say on coming in…"
		),
		StoryField.new(&"stock", StoryField.Kind.OFFERS, "For sale", "Add something to sell…"),
		StoryField.new(
			&"lessons", StoryField.Kind.OFFERS, "Enchantments to learn", "Add something to teach…"
		),
		StoryField.new(&"has_beds", StoryField.Kind.SWITCH, "Has beds to sleep in"),
		StoryField.new(&"has_rumours", StoryField.Kind.SWITCH, "Tells rumours"),
		StoryField.new(&"needs_finished", StoryField.Kind.MARK, "Appears", "From the start"),
	]
	if place.house_price > 0:
		out.append_array(_house())
	out.append(StoryField.new(&"id", StoryField.Kind.ID, "Id", "Saved games know it by this"))
	out.append(StoryField.new(&"position", StoryField.Kind.PLACE, "Where"))
	return out


## What only matters where the house is for sale
static func _house() -> Array[StoryField]:
	return [
		StoryField.new(&"house_price", StoryField.Kind.NUMBER, "What the house costs").within(
			1, 1_000_000, 50
		),
		StoryField.new(
			&"owned_name",
			StoryField.Kind.LINE,
			"Its name once it’s theirs",
			"What it’s called then"
		),
		StoryField.new(
			&"owned_greeting",
			StoryField.Kind.TEXT,
			"They say once it’s theirs",
			"What they say on coming in then…"
		),
	]


## What can be changed about things on the map, next to the map itself
static func _map_thing(thing: Resource) -> Array[StoryField]:
	match class_of(thing):
		&"PlaceDefinition":
			return _place(thing)
		&"StallSpot":
			return [
				StoryField.new(&"display_name", StoryField.Kind.LINE, "Name", "What it’s called"),
				(
					StoryField
					. new(&"backdrop", StoryField.Kind.PICTURE, "Behind the people", "No picture")
					. with_prefix("stall_")
				),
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
