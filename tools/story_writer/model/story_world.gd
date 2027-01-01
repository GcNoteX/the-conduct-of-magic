@tool
class_name StoryWorld
extends RefCounted

## Everything the story tool can change: the town with its quests, stalls, places and map, and
## all people, visitors and goods, also the ones nothing uses yet. Enchantments, and what items are
## made of, are only there to pick from.

var town: TownDefinition
var people: Array[PersonDefinition] = []
var visitors: Array[VisitorNeed] = []
var goods: Array[GoodsDefinition] = []
var shapes: Array[EnchantmentShape] = []
var essences: Array[EssenceDefinition] = []
var reagents: Array[ReagentDefinition] = []


## Every resource that has a file of its own. What others point to comes first, and the town last.
func files() -> Array[Resource]:
	var out: Array[Resource] = []
	out.append_array(goods)
	out.append_array(people)
	out.append_array(visitors)
	out.append_array(town.quests)
	out.append_array(town.stalls)
	out.append(town.terrain)
	out.append(town)
	return out


func paths() -> Array[String]:
	var out: Array[String] = []
	for thing in files():
		out.append(thing.resource_path)
	return out


func spots() -> Array[MapSpot]:
	var out: Array[MapSpot] = []
	out.append_array(town.quests)
	out.append_array(town.places)
	out.append_array(town.stalls)
	return out


## The quest a step or choice belongs to, or null
func quest_of(thing: Object) -> QuestDefinition:
	for quest in town.quests:
		if thing == quest or (thing is QuestStep and thing in quest.steps):
			return quest
		for step in quest.steps:
			if thing is QuestChoice and thing in step.choices:
				return quest
	return null


## The place something for sale or a lesson belongs to, or null
func place_of(thing: Object) -> PlaceDefinition:
	for place in town.places:
		if thing == place or (thing is StockLine and thing in place.stock):
			return place
		if thing is LessonDefinition and thing in place.lessons:
			return place
	return null


## The places that sell something
func sellers_of(item: GoodsDefinition) -> Array[PlaceDefinition]:
	return town.places.filter(
		func(p: PlaceDefinition) -> bool:
			return p.stock.any(func(l: StockLine) -> bool: return l.goods == item)
	)


## Everything that is asked for, as [the quest or visitor, what they want]
func wants() -> Array[Array]:
	var out: Array[Array] = []
	for quest in town.quests:
		for step in quest.steps:
			for choice in step.choices:
				if choice.wanted != null:
					out.append([quest, choice.wanted])
	for visitor in visitors:
		if visitor.wanted != null:
			out.append([visitor, visitor.wanted])
	return out


## The quests and visitors that ask for exactly this
func askers_for(item: GoodsDefinition) -> Array[Resource]:
	var out: Array[Resource] = []
	for want in wants():
		if want[1].goods == item and want[0] not in out:
			out.append(want[0])
	return out


## The stalls somebody comes to
func stalls_of(visitor: VisitorNeed) -> Array[StallSpot]:
	return town.stalls.filter(func(s: StallSpot) -> bool: return visitor in s.visitors)


## Everything a person is used for: quests, visitors and places
func uses_of(person: PersonDefinition) -> Array[Resource]:
	var out: Array[Resource] = []
	out.append_array(town.quests.filter(func(q: Resource) -> bool: return q.person == person))
	out.append_array(visitors.filter(func(v: Resource) -> bool: return v.person == person))
	out.append_array(town.places.filter(func(p: Resource) -> bool: return p.keeper == person))
	return out


## What to call something in lists and messages
static func title_of(thing: Object) -> String:
	if thing is QuestDefinition:
		return thing.title if not thing.title.is_empty() else "A quest without a name"
	if thing is VisitorNeed:
		return first_words(thing.words) if not thing.words.is_empty() else "A visitor without words"
	if thing is PersonDefinition:
		return _name_or(thing, "Somebody without a name")
	if thing is MapSpot or thing is GoodsDefinition:
		return _name_or(thing, "Something without a name")
	return _title_on_map(thing)


static func _title_on_map(thing: Object) -> String:
	if thing is TownDefinition:
		return "The town"
	if thing is TerrainArea:
		return thing.display_name
	if thing is MapPatch and thing.display_name.is_empty():
		return file_words(thing.texture.resource_path) if thing.texture != null else "No picture"
	return thing.display_name if thing is MapPatch else ""


static func _name_or(thing: Object, none: String) -> String:
	var name: String = thing.get(&"display_name")
	return name if not name.is_empty() else none


## The same, but a visitor goes by their own name with the start of what they say
static func name_of(thing: Object) -> String:
	if thing is VisitorNeed:
		var name: String = thing.person.display_name if thing.person != null else "A visitor"
		return "%s: “%s”" % [name, first_words(thing.words, 24)]
	return title_of(thing)


## The start of some words, for a list
static func first_words(words: String, most: int = 46) -> String:
	var line := words.replace("\n", " ").strip_edges()
	if line.length() <= most:
		return line
	var cut := line.rfind(" ", most)
	return line.left(cut if cut > most / 2 else most).rstrip(" ,.;:") + "…"


## A file's name as words: "farms_thanks.webp" is "Farms thanks"
static func file_words(path: String) -> String:
	return StoryMarks.words_of(StringName(path.get_file().get_basename()))
