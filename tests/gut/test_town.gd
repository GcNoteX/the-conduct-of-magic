extends GutTest

## The town prototype: walking, energy, resting, shops, the bag, saving, and a bot that plays whole
## runs. Quests and the stall are in test_town_quests.gd.

const TOWN := preload("res://town/content/town.tres")
const FLAME := preload("res://enchanting/content/enchantments/flaming_blade.tres")
const MENDING := preload("res://enchanting/content/enchantments/mending.tres")
const SAVE := "user://test_town_run.json"
const DAYS_TO_WIN := 8

var session: TownSession


func before_each() -> void:
	session = TownSession.new(TOWN, null, 1)


func after_all() -> void:
	SaveStore.remove(SAVE)


func test_only_walking_uses_energy() -> void:
	var market := _place(&"market")
	session.buy(market, 0)
	session.advance(300.0)
	assert_eq(session.run.energy, TownTravel.FULL_ENERGY)
	_walk_to(market.position)
	assert_lt(session.run.energy, TownTravel.FULL_ENERGY)
	assert_true(session.is_at(market.position))


func test_stops_when_energy_runs_out() -> void:
	watch_signals(session.travel)
	session.run.energy = 1.0
	_walk_to(_place(&"camp").position)
	assert_eq(session.run.energy, 0.0)
	assert_signal_emitted(session.travel, "ran_out_of_energy")
	assert_false(session.is_at(_place(&"camp").position))


func test_a_bed_is_faster_than_the_ground() -> void:
	session.run.energy = 0.0
	assert_almost_eq(
		session.travel.energy_after_rest(60.0, true),
		session.travel.energy_after_rest(120.0, false),
		0.01
	)
	assert_almost_eq(
		session.travel.energy_after_rest(session.travel.minutes_to_full(true), true), 100.0, 0.01
	)


func test_full_energy_is_a_day_of_walking() -> void:
	assert_almost_eq(session.travel.walking_left(), TownClock.DAY, 0.1)


func test_an_enchanted_item_can_be_enchanted_again() -> void:
	var bot := TownBot.new(session)
	var goods := _goods(&"iron_dagger")
	var flame := bot.design_for(goods, [FLAME])
	var both := bot.design_for(goods, [FLAME, MENDING])
	session.run.bag.add(goods)
	var dagger := session.run.bag.contents[0]
	for reagent in both.cost():
		session.run.bag.add(_goods_of(reagent), 2)
	session.enchant(dagger, flame)
	assert_true(dagger.can_be_enchanted())
	var board := session.board_for(dagger)
	assert_eq(board.reagents, flame.reagents, "it opens as it was left")
	assert_eq(board.placed.size(), flame.placed.size())
	assert_true(board.to_design().same_result(flame))
	session.enchant(dagger, both)
	assert_eq(dagger.design, both)
	var left := session.run.bag.reagents()
	var cost := both.cost()
	for reagent in cost:
		assert_eq(left.get(reagent, 0), 2 - cost[reagent], "only what was added is paid for")
	assert_eq(session.run.designs.size(), 2, "designs can be repeated")


func test_bag_slots() -> void:
	var bag := TownBag.new()
	var shield := _goods(&"iron_shield")
	var timber := _goods(&"timber")
	for i in 3:
		bag.add(shield)
	bag.add(timber, 3)
	assert_eq(bag.used_slots(), TownBag.SLOTS)
	assert_true(bag.has_room_for(timber), "there's room on the second stack")
	assert_false(bag.has_room_for(timber, 2))
	bag.take(timber, 2)
	assert_eq(bag.count_of(timber), 1)
	assert_eq(bag.used_slots(), TownBag.SLOTS - 1)


func test_goods_come_back_in_the_morning() -> void:
	var market := _place(&"market")
	session.buy(market, 0)
	assert_eq(session.stock_left(market, 0), market.stock[0].each_morning - 1)
	session.advance(TownClock.next_morning(session.run.minutes) - session.run.minutes)
	assert_eq(session.day(), 2)
	assert_eq(session.stock_left(market, 0), market.stock[0].each_morning)


func test_saving_keeps_everything() -> void:
	TownBot.new(session).play(2)
	var text := TownSaveFile.for_run(session.run).as_text()
	assert_eq(SaveStore.write_text(SAVE, text, TownSaveFile.is_whole), OK)
	var loaded := TownSaveFile.open(SAVE).to_run(TOWN)
	assert_not_null(loaded)
	var again := TownSession.new(TOWN, loaded)
	assert_eq(loaded.summary(), session.run.summary())
	assert_eq(loaded.stock, session.run.stock)
	assert_eq(loaded.shapes, session.run.shapes, "shapes are still the game's own")
	assert_eq(loaded.finished, session.run.finished)
	assert_eq(loaded.quest_answers, session.run.quest_answers)
	assert_eq(loaded.last_seen.keys(), session.run.last_seen.keys())
	for person in loaded.last_seen:
		assert_almost_eq(loaded.last_seen[person], session.run.last_seen[person], 0.001)
	assert_gt(loaded.requests.size(), 0)
	assert_eq(loaded.requests.size(), session.run.requests.size())
	assert_has(TOWN.stalls, loaded.requests[0].spot, "stalls are still the game's own")
	assert_has(loaded.requests[0].spot.visitors, loaded.requests[0].need)
	assert_eq(again.day(), session.day())


func test_a_bot_can_buy_the_house() -> void:
	for luck in [2, 3]:
		var run := TownSession.new(TOWN, null, luck)
		assert_true(TownBot.new(run).play(DAYS_TO_WIN), "run %d" % luck)
		assert_true(run.has_house())


func test_the_clock_moves_ten_minutes_at_a_time() -> void:
	assert_eq(TownClock.clock_text(489.9), "8:00")
	assert_eq(TownClock.clock_text(490.0), "8:10")
	assert_eq(TownClock.clock_text(TownClock.DAY + 59.0, RestPanel.TICK), "0:00")


func _walk_to(point: Vector2) -> void:
	session.travel.start_walking(session.travel.plan_route(point))
	while session.travel.is_walking():
		session.travel.walk(5.0)


func _goods(id: StringName) -> GoodsDefinition:
	for place in TOWN.places:
		for line in place.stock:
			if line.goods.id == id:
				return line.goods
	return null


func _place(id: StringName) -> PlaceDefinition:
	for place in TOWN.places:
		if place.id == id:
			return place
	return null


func _goods_of(reagent: ReagentDefinition) -> GoodsDefinition:
	for place in TOWN.places:
		for line in place.stock:
			if line.goods.reagent == reagent:
				return line.goods
	return null
