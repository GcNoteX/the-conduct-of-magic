@tool
class_name StoryInUse
extends RefCounted

## Says in plain words why a place, a stall or goods can't be deleted yet

const TEST_STARTS := "res://town/dev/starts"
## More names than this become “and 3 more”
const MOST_NAMES := 3


## Why something has to stay, or "" if it can go
static func reason(world: StoryWorld, thing: Resource) -> String:
	if thing is PlaceDefinition:
		return _why_place(world, thing)
	if thing is StallSpot:
		return _why_stall(world, thing)
	if thing is GoodsDefinition:
		return _why_goods(world, thing)
	return ""


## Names one after the other, such as “Bram, Marta and 2 more”
static func list_names(names: Array[String]) -> String:
	var shown := names.slice(0, MOST_NAMES)
	var last := ""
	if names.size() > MOST_NAMES:
		last = "%d more" % (names.size() - MOST_NAMES)
	elif shown.size() > 1:
		last = shown.pop_back()
	var out := ", ".join(shown)
	return out if last.is_empty() else "%s and %s" % [out, last]


## A place has to stay if something asked for could no longer be made or bought without it
static func _why_place(world: StoryWorld, place: PlaceDefinition) -> String:
	if place.house_price > 0 and world.town.house_price() > 0:
		var houses := world.town.places.filter(
			func(p: PlaceDefinition) -> bool: return p.house_price > 0
		)
		if houses.size() == 1:
			return "It’s the only house for sale, and buying it is how the game is won."
	if place.stock.is_empty() and place.lessons.is_empty():
		return ""
	var recipes := StoryRecipes.new(world)
	var wants := world.wants().filter(
		func(want: Array) -> bool: return recipes.problem_with(want[1]).is_empty()
	)
	var places := world.town.places
	world.town.places = places.filter(func(p: PlaceDefinition) -> bool: return p != place)
	var out := ""
	for want in wants:
		var problem := recipes.problem_with(want[1])
		if not problem.is_empty():
			problem = problem[0].to_lower() + problem.substr(1)
			out = "%s needs it. Without it, %s" % [_quoted(want[0]), problem]
			break
	world.town.places = places
	return out


static func _why_stall(world: StoryWorld, stall: StallSpot) -> String:
	if world.town.stalls.size() == 1:
		return "It’s the only stall, and the player earns their gold there."
	var names: Array[String] = []
	for visitor in stall.visitors:
		if world.stalls_of(visitor).size() == 1:
			var name := visitor.person.display_name if visitor.person != null else "Somebody"
			if name not in names:
				names.append(name)
	if names.is_empty():
		return ""
	var words := "%s %s nowhere else. Let them come to another stall first, under Visitors."
	return words % [list_names(names), "comes" if names.size() == 1 else "come"]


static func _why_goods(world: StoryWorld, goods: GoodsDefinition) -> String:
	var sellers: Array[String] = []
	sellers.assign(world.sellers_of(goods).map(_quoted))
	if not sellers.is_empty():
		var verb := "sells" if sellers.size() == 1 else "sell"
		return "%s %s it. Take it off the list there first." % [list_names(sellers), verb]
	var askers: Array[String] = []
	askers.assign(world.askers_for(goods).map(_quoted))
	if not askers.is_empty():
		var verb := "asks" if askers.size() == 1 else "ask"
		return "%s %s for it. Let them want something else first." % [list_names(askers), verb]
	for file in ResourceLoader.list_directory(TEST_STARTS):
		var path := TEST_STARTS.path_join(file)
		if goods.resource_path in FileAccess.get_file_as_string(path):
			return "The test start “%s” has it in the bag." % StoryWorld.file_words(file)
	return ""


static func _quoted(thing: Resource) -> String:
	return (
		StoryWorld.name_of(thing) if thing is VisitorNeed else "“%s”" % StoryWorld.title_of(thing)
	)
