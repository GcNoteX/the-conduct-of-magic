extends GutTest

## Places, stalls and goods in the story tool: making them, what they sell and teach, what the tool
## says about them, and why some can't be deleted

const WARDING := preload("res://enchanting/content/enchantments/warding.tres")
const TEMPERING := preload("res://enchanting/content/enchantments/tempering.tres")
const TRY_IT := preload("res://tools/story_writer/try_it.gd")
## Ground that can be walked on, away from everything else
const FREE_SPOT := Vector2(700, 1300)

var document: StoryDocument
var shops: StoryShopMaker
var checker: StoryChecker


func before_each() -> void:
	document = StoryCopy.open()
	shops = StoryShopMaker.new(StoryMaker.new(document))
	checker = StoryChecker.new(document.world)


func test_the_town_as_it_is_has_nothing_to_look_at() -> void:
	var found := checker.check().filter(
		func(p: StoryProblem) -> bool: return p.kind != StoryProblem.Kind.NOTE
	)
	assert_eq(found.map(func(p: StoryProblem) -> String: return p.text), [])


func test_a_shop_from_nothing_is_saved_and_read_again() -> void:
	var before := document.files.texts()
	var place := shops.add_place("Test shop", FREE_SPOT)
	assert_eq(place.id, &"test_shop")
	_assert_found(place, &"keeper", "Nobody keeps it")
	_assert_found(place, &"greeting", "Nobody says anything")
	_assert_found(place, &"stock", "sells nothing and teaches nothing")
	document.set_value(place, &"keeper", document.world.people[0])
	document.set_value(place, &"greeting", "Testing.")
	for id: StringName in [&"iron_ring", &"ruby", &"steel_dagger"]:
		shops.sell(place, _goods(id))
	shops.teach(place, TEMPERING)
	assert_eq(_found(place, &"stock"), "")
	assert_eq(document.dirty_files(), [document.world.town] as Array[Resource])
	assert_true(document.save())
	var after := document.files.texts()
	for path in before:
		if path != document.world.town.resource_path:
			assert_eq(after[path], before[path], path)
	document.load_all()
	var again: PlaceDefinition = document.world.town.places.back()
	assert_eq(StorySnapshot.text_of(again), StorySnapshot.text_of(place))
	assert_has(document.world.goods, again.stock[0].goods, "the same copy, not another")


func test_a_new_line_only_adds_lines_to_the_file() -> void:
	var path := document.world.town.resource_path
	var before := document.files.texts()[path].split("\n")
	shops.sell(_place(&"camp"), _goods(&"iron_ring"))
	assert_true(document.save())
	var after := document.files.texts()[path].split("\n")
	var gone: Array[String] = []
	for line in before:
		if line not in after:
			gone.append(line)
	assert_eq(gone.size(), 1, "only the list itself")
	assert_eq(after.size(), before.size() + 6)


func test_something_new_to_sell_costs_what_it_costs_elsewhere() -> void:
	var market_line := _place(&"market").stock[0]
	var line := shops.sell(_place(&"inn"), market_line.goods)
	assert_eq(line.price, market_line.price)
	assert_eq(line.each_morning, market_line.each_morning)
	var goods := shops.copy_goods(_goods(&"iron_ring"), "Test ring")
	assert_eq(shops.sell(_place(&"inn"), goods).price, goods.worth)


func test_prices_that_make_no_sense() -> void:
	var line := _place(&"market").stock[0]
	line.price = floori(line.goods.worth * StoryShopChecker.TOO_CHEAP) - 1
	_assert_found(line, &"price", "gold for nothing")
	line.price = line.goods.worth * 2
	_assert_found(line, &"price", "only pay %d" % line.goods.worth)
	line.price = line.goods.worth
	assert_eq(_found(line, &"price"), "")
	line.each_morning = 0
	_assert_found(line, &"each_morning", "none in the morning")


func test_the_same_thing_twice() -> void:
	var market := _place(&"market")
	var line := shops.sell(market, market.stock[0].goods)
	_assert_found(line, &"goods", "twice")
	assert_eq(_found(market.stock[0], &"goods"), "", "only said once")
	var library := _place(&"library")
	var lesson := shops.teach(library, WARDING)
	_assert_found(lesson, &"shape", "here twice")
	library.lessons.erase(lesson)
	var elsewhere := shops.teach(market, WARDING)
	_assert_found(elsewhere, &"shape", "“Library” teaches Warding too")
	elsewhere.shape = document.world.town.start_shapes[0]
	_assert_found(elsewhere, &"shape", "from the start")


func test_the_house() -> void:
	var house := _place(&"house")
	assert_eq(_found(house, &"greeting"), "")
	house.house_price = 1200
	_assert_found(house, &"greeting", "They say 1,000 gold, but it costs 1,200")
	house.owned_name = ""
	_assert_found(house, &"owned_name", "no name")
	shops.set_house_for_sale(_place(&"inn"), true)
	_assert_found(house, &"house_price", "“The inn” is for sale too")
	document.undo()
	shops.set_house_for_sale(house, false)
	_assert_found(document.world.town, &"places", "can’t be won")


func test_goods_that_are_not_ready() -> void:
	var goods := shops.copy_goods(_goods(&"iron_ring"), "Iron ring")
	assert_eq(goods.id, &"iron_ring_2")
	_assert_found(goods, &"display_name", "same name")
	goods.icon = null
	_assert_found(goods, &"icon", "no picture")
	goods.worth = 0
	_assert_found(goods, &"worth", "nothing for it")
	goods.stack = 3
	_assert_found(goods, &"stack", "all 3")
	goods.kind = GoodsDefinition.Kind.NONE
	_assert_found(goods, &"kind", "some kind of item")
	goods.kind = GoodsDefinition.Kind.RING
	goods.essence = null
	_assert_found(goods, &"essence", "made of something")


func test_new_goods_are_saved_before_the_place_that_sells_them() -> void:
	var goods := shops.copy_goods(_goods(&"iron_ring"), "Test ring")
	shops.sell(_place(&"market"), goods)
	assert_true(document.save())
	assert_true(FileAccess.file_exists(StoryCopy.FOLDER + "/goods/test_ring.tres"))
	document.load_all()
	assert_eq(_place(&"market").stock.back().goods, _goods(&"test_ring"))
	assert_false("uid=" in document.text_on_disk(goods.resource_path))


func test_places_in_use_cannot_be_deleted() -> void:
	var count := document.world.town.places.size()
	assert_string_contains(shops.delete(_place(&"market")), "“The broken bridge” needs it")
	assert_string_contains(shops.delete(_place(&"library")), "Without it, nobody teaches Warding")
	assert_string_contains(shops.delete(_place(&"house")), "only house for sale")
	assert_eq(document.world.town.places.size(), count)
	assert_false(document.can_undo())
	var copy := shops.copy_place(_place(&"market"))
	assert_ne(copy.stock[0], _place(&"market").stock[0])
	assert_eq(shops.delete(_place(&"market")), "", "now there is another one")
	document.undo()
	assert_eq(shops.delete(copy), "")
	assert_eq(document.world.town.places.size(), count)


func test_stalls_in_use_cannot_be_deleted() -> void:
	var stall := document.world.town.stalls[0]
	assert_string_contains(shops.delete(stall), "come nowhere else")
	var copy := shops.copy_stall(stall)
	assert_eq(copy.visitors, stall.visitors)
	assert_eq(shops.delete(stall), "", "they all come to the copy too")
	assert_true(document.save())
	assert_false(FileAccess.file_exists(stall.resource_path))
	document.undo()
	assert_eq(shops.delete(copy), "")


func test_a_new_stall() -> void:
	var stall := shops.add_stall("Test stall", FREE_SPOT)
	assert_not_null(stall.backdrop)
	_assert_found(stall, &"visitors", "Nobody comes here yet")
	document.save()
	document.load_all()
	assert_eq(document.world.town.stalls.back().display_name, "Test stall")


func test_goods_in_use_cannot_be_deleted() -> void:
	assert_string_contains(shops.delete(_goods(&"timber")), "“Market” sells it")
	for place in document.world.town.places:
		place.stock = []
	assert_string_contains(shops.delete(_goods(&"timber")), "“The broken bridge” asks for it")
	var goods := shops.copy_goods(_goods(&"timber"), "Test planks")
	assert_eq(shops.delete(goods), "")
	assert_does_not_have(document.world.goods, goods)


func test_names_one_after_the_other() -> void:
	assert_eq(StoryInUse.list_names(["A"]), "A")
	assert_eq(StoryInUse.list_names(["A", "B", "C"]), "A, B and C")
	assert_eq(StoryInUse.list_names(["A", "B", "C", "D", "E"]), "A, B, C and 2 more")


func test_places_on_top_of_each_other() -> void:
	var place := shops.add_place("Test shop", _place(&"inn").position + Vector2(10, 0))
	_assert_found(place, &"position", "on top of “The inn”")
	place.position = FREE_SPOT
	assert_eq(_found(place, &"position"), "")


func test_what_is_not_saved_comes_back() -> void:
	var goods := shops.copy_goods(_goods(&"iron_ring"), "Test ring")
	var place := shops.add_place("Test shop", FREE_SPOT)
	shops.sell(place, goods).price = 33
	shops.teach(place, WARDING)
	shops.add_stall("Test stall", FREE_SPOT + Vector2(90, 0))
	StoryUnsaved.keep(document)
	var again := StoryDocument.new(StoryFiles.new(StoryCopy.FOLDER))
	again.load_all()
	assert_string_contains(StoryUnsaved.bring_back(again), "Test ring")
	var line: StockLine = again.world.town.places.back().stock[0]
	assert_eq(line.price, 33)
	assert_has(again.world.goods, line.goods)
	assert_eq(again.world.town.stalls.back().display_name, "Test stall")
	assert_eq(StorySnapshot.text_of(again.world.town), StorySnapshot.text_of(document.world.town))


func test_a_place_can_be_tried_in_the_real_town() -> void:
	assert_true(StoryTrial.write_plan(_place(&"inn")))
	var place := StoryTrial.read_plan() as PlaceDefinition
	assert_eq(place.id, &"inn")
	var host: Node = TRY_IT.new()
	add_child_autofree(host)
	var screen := host.get_child(0) as TownScreen
	assert_true(screen.session.is_at(place.position))
	assert_eq(screen.session.run.gold, StoryTrial.PLENTY)


func test_pictures_for_goods_and_stalls() -> void:
	for path in StoryPictures.find("stall_"):
		assert_eq(load(path).get_size(), Vector2(1920, 1080), path)
		assert_false("table" in path)
	var items := StoryPictures.find_icons(true)
	for goods in document.world.goods:
		assert_has(items, goods.icon.resource_path)


func _place(id: StringName) -> PlaceDefinition:
	for place in document.world.town.places:
		if place.id == id:
			return place
	return null


func _goods(id: StringName) -> GoodsDefinition:
	for goods in document.world.goods:
		if goods.id == id:
			return goods
	return null


func _found(thing: Resource, property: StringName) -> String:
	for problem in checker.check():
		if problem.thing == thing and problem.property == property:
			return problem.text
	return ""


func _assert_found(thing: Resource, property: StringName, words: String) -> void:
	assert_string_contains(_found(thing, property), words)
