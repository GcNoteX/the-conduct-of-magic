@tool
class_name StoryShopChecker
extends RefCounted

## Reads through what places sell and teach, the house, the stalls and the goods themselves, and
## lists what is missing or hardly meant that way. StoryChecker adds this to everything else.

const BREAKS := StoryProblem.Kind.BREAKS
const LOOK := StoryProblem.Kind.LOOK
const NOTE := StoryProblem.Kind.NOTE
## Items are meant to cost less than they're worth, as buying and enchanting them is how the
## player earns. Below this part of what they're worth, it takes no work at all.
const TOO_CHEAP := 0.5
## Above this many times what an item is worth, enchanting it hardly pays
const TOO_DEAR := 1.5

var world: StoryWorld
var recipes: StoryRecipes

var _found: Array[StoryProblem] = []
## Whose turn it is, for `_add`
var _home: Resource
var _priced := RegEx.create_from_string("([0-9][0-9,.]*) gold")


func _init(new_world: StoryWorld, new_recipes: StoryRecipes) -> void:
	world = new_world
	recipes = new_recipes


func check() -> Array[StoryProblem]:
	_found.clear()
	for place in world.town.places:
		_home = place
		_check_place(place)
	for stall in world.town.stalls:
		_home = stall
		_check_stall(stall)
	for goods in world.goods:
		_home = goods
		_check_goods(goods)
	if world.town.house_price() < 1:
		_home = world.town
		_add(BREAKS, "No house is for sale, so the game can’t be won.", world.town, &"places")
	return _found


func _check_place(place: PlaceDefinition) -> void:
	_need_words(place, &"greeting", "Nobody says anything on coming in.", LOOK)
	_check_room_around(place)
	var is_empty := place.stock.is_empty() and place.lessons.is_empty()
	if is_empty and not (place.has_beds or place.has_rumours or place.house_price > 0):
		_add(LOOK, "It sells nothing and teaches nothing yet.", place, &"stock")
	for line in place.stock:
		_check_line(place, line)
	for lesson in place.lessons:
		_check_lesson(place, lesson)
	if place.house_price > 0:
		_check_house(place)


func _check_line(place: PlaceDefinition, line: StockLine) -> void:
	if line.goods == null:
		_add(BREAKS, "It doesn’t say what is for sale.", line, &"goods")
		return
	var name := StoryWorld.title_of(line.goods)
	var same := place.stock.filter(func(l: StockLine) -> bool: return l.goods == line.goods)
	if same.find(line) > 0:
		_add(LOOK, "%s is on the list twice." % name, line, &"goods")
	if line.each_morning < 1:
		_add(LOOK, "%s: there are none in the morning." % name, line, &"each_morning")
	var worth := line.goods.worth
	if worth < 1 or line.goods.essence == null:
		return
	if line.price < worth * TOO_CHEAP:
		var words := "%s costs %d, and people pay %d for it. That’s gold for nothing."
		_add(LOOK, words % [name, line.price, worth], line, &"price")
	elif line.price > worth * TOO_DEAR:
		var words := "%s costs %d, and people only pay %d for it before enchanting."
		_add(LOOK, words % [name, line.price, worth], line, &"price")


func _check_lesson(place: PlaceDefinition, lesson: LessonDefinition) -> void:
	if lesson.shape == null:
		_add(BREAKS, "It doesn’t say what is taught.", lesson, &"shape")
		return
	var name := lesson.shape.display_name
	var same := place.lessons.filter(
		func(l: LessonDefinition) -> bool: return l.shape == lesson.shape
	)
	if same.find(lesson) > 0:
		_add(LOOK, "%s is taught here twice." % name, lesson, &"shape")
	if lesson.shape in world.town.start_shapes:
		_add(LOOK, "Everybody knows %s from the start." % name, lesson, &"shape")
	for other in recipes.teachers(lesson.shape):
		if other != place:
			var words := "“%s” teaches %s too."
			_add(LOOK, words % [StoryWorld.title_of(other), name], lesson, &"shape")


func _check_house(place: PlaceDefinition) -> void:
	_need_words(place, &"owned_name", "It has no name for once the player owns it.", BREAKS)
	_need_words(place, &"owned_greeting", "Nothing is said once the player owns it.", LOOK)
	var price := CandlelitStyles.number(place.house_price)
	var said := _priced.search(place.greeting)
	if said != null and said.get_string(1) not in [price, str(place.house_price)]:
		var words := "They say %s gold, but it costs %s."
		_add(LOOK, words % [said.get_string(1), price], place, &"greeting")
	for other in world.town.places:
		if other != place and other.house_price > 0:
			var words := "“%s” is for sale too, and the player can only buy one."
			_add(LOOK, words % StoryWorld.title_of(other), place, &"house_price")


func _check_stall(stall: StallSpot) -> void:
	_need_words(stall, &"display_name", "The stall has no name.", BREAKS)
	_check_room_around(stall)
	if stall.backdrop == null:
		_add(BREAKS, "There’s no picture behind the people.", stall, &"backdrop")
	if stall.visitors.is_empty():
		_add(LOOK, "Nobody comes here yet.", stall, &"visitors")


## Places and stalls on top of each other can't be told apart by the player
func _check_room_around(spot: MapSpot) -> void:
	for other in world.spots():
		if other == spot or other is QuestDefinition:
			continue
		if other.position.distance_to(spot.position) < StoryChecker.TOO_CLOSE:
			var words := "It stands on top of “%s” on the map."
			_add(LOOK, words % StoryWorld.title_of(other), spot, &"position")


func _check_goods(goods: GoodsDefinition) -> void:
	_need_words(goods, &"display_name", "It has no name.", BREAKS)
	if goods.icon == null:
		_add(BREAKS, "It has no picture.", goods, &"icon")
	for other in world.goods:
		if other != goods and other.display_name == goods.display_name:
			_add(LOOK, "Something else has the same name.", goods, &"display_name")
			break
	if world.sellers_of(goods).is_empty():
		_add(NOTE, "Nobody sells it yet.", goods, &"id")
	var is_item := goods.kind != GoodsDefinition.Kind.NONE
	if goods.essence == null:
		if is_item:
			_add(LOOK, "It can’t be enchanted until it’s made of something.", goods, &"essence")
		return
	if not is_item:
		_add(LOOK, "Hardly anybody asks for it until it’s some kind of item.", goods, &"kind")
	if goods.worth < 1:
		_add(LOOK, "People pay nothing for it.", goods, &"worth")
	if goods.stack > 1:
		var words := "One enchantment would go on all %d, and they’d be sold as one."
		_add(LOOK, words % goods.stack, goods, &"stack")


func _need_words(thing: Resource, property: StringName, text: String, kind: int) -> void:
	if String(thing.get(property)).strip_edges().is_empty():
		_add(kind, text, thing, property)


func _add(kind: StoryProblem.Kind, text: String, thing: Resource, property: StringName) -> void:
	_found.append(StoryProblem.new(kind, text, _home, thing, property))
