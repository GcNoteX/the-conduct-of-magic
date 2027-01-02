extends GutTest

## What the second round of playtests ran into, so that it stays fixed

const TOWN := preload("res://town/content/town.tres")

var stage: TownStage
var screen: TownScreen


func before_each() -> void:
	TownStage.use_default_settings()
	stage = TownStage.create(self)
	screen = stage.screen


func after_all() -> void:
	TownStage.restore_settings()


func test_sleeping_until_morning_works_at_any_hour() -> void:
	var rest := screen._rest_panel
	for hour: float in [6.5, 10.0, 13.0, 23.0, 26.0]:
		screen.session.run.minutes = hour * TownClock.HOUR
		rest.open(screen.session)
		(rest._quick.get_child(1) as Button).pressed.emit()
		var wakes := screen.session.run.minutes + rest._slider.value * TownClock.HOUR
		assert_between(wakes, 1800.0, 1829.0, "from %s" % hour)


func test_a_bought_house_is_no_longer_for_sale() -> void:
	var session := screen.session
	var at := TOWN.places.find_custom(func(p: PlaceDefinition) -> bool: return p.house_price > 0)
	var house := TOWN.places[at]
	assert_eq(session.run.name_of(house), house.display_name)
	session.run.gold = house.house_price
	session.buy_house(house)
	assert_eq(session.run.name_of(house), house.owned_name)
	assert_ne(house.owned_greeting, "")


func test_places_keep_their_row_when_somebody_joins_the_list() -> void:
	var list := GoToList.new()
	add_child_autofree(list)
	list.open(screen.session)
	var before := list._rows.get_children().map(func(b: Button) -> String: return b.text)
	screen.session.run.quest_answers[TOWN.quests[0].id] = PackedInt32Array()
	list.open(screen.session)
	var after := list._rows.get_children().map(func(b: Button) -> String: return b.text)
	assert_eq(after.size(), before.size() + 1)
	assert_eq(after.slice(1), before)


func test_quote_marks_inside_speech_are_single() -> void:
	assert_eq(CandlelitStyles.spoken("“Warded.” Good."), "“‘Warded.’ Good.”")


func test_enchanting_again_says_which_reagents_are_lost() -> void:
	var carried := CarriedGoods.create(_goods_with_essence())
	var session := screen.session
	session.run.bag.add(carried.goods)
	var bench := EnchantingScreen.new()
	add_child_autofree(bench)
	bench.set_already_in({_reagent(): 2} as Dictionary[ReagentDefinition, int])
	var designs: Array[EnchantingDesign] = []
	bench.open("", "", session.board_for(carried), session.reagents_for(carried), designs)
	assert_string_contains(
		bench._loss_of(bench.board.reagents), "2 %s" % _reagent().display_name.to_lower()
	)
	bench.set_already_in({} as Dictionary[ReagentDefinition, int])
	assert_eq(bench._loss_of(bench.board.reagents), "")


func test_the_whole_map_moves_aside_for_the_notebook_and_bag() -> void:
	var map := screen._map
	map.shows_whole = true
	map._out = 1.0
	Settings.interface.hud = InterfacePreferences.Hud.SIDEBAR
	screen._lay_out()
	var middle := map._map_rect().get_center().x
	assert_almost_eq(middle, map.size.x / 2.0, 1.0)
	Settings.interface.hud = InterfacePreferences.Hud.KEEPSAKES
	screen._lay_out()
	assert_gt(map._map_rect().get_center().x, middle + 20.0)
	assert_true(Rect2(Vector2.ZERO, map.size).encloses(map._map_rect()))
	var point := Vector2(300, 400)
	assert_almost_eq(map.map_point(map.global_position + map.to_screen(point)), point, Vector2.ONE)


func _goods_with_essence() -> GoodsDefinition:
	return _stocked(func(g: GoodsDefinition) -> bool: return g.essence != null)


func _reagent() -> ReagentDefinition:
	return _stocked(func(g: GoodsDefinition) -> bool: return g.reagent != null).reagent


func _stocked(is_right: Callable) -> GoodsDefinition:
	for place in TOWN.places:
		for line in place.stock:
			if is_right.call(line.goods):
				return line.goods
	return null
