extends GutTest

## The village opening's rules and content, without the screen: waiting,
## enchanting, handing over, the evenings and saving

var village: VillageDefinition = load("res://village/content/village.tres")
var session: VillageSession


func before_each() -> void:
	session = VillageSession.new(village, null, 7)


func test_somebody_from_the_door_to_paying() -> void:
	session.let_in()
	var visitor := session.run.inside[0]
	assert_true(session.take(visitor))
	assert_eq(session.run.job, visitor)
	assert_ne(
		session.bench.enchant(visitor, _design(village.weapon_enchantments[0])), "", "wrong one"
	)
	assert_false(session.hand_over(visitor), "not done yet")
	var before := session.bench.reagent_count(session.bench.reagents()[0])
	assert_eq(session.bench.enchant(visitor, _design(visitor.shape)), "")
	assert_lt(session.bench.reagent_count(session.bench.reagents()[0]), before)
	session.let_in()
	assert_false(session.hand_over(session.run.inside[1]), "it isn't theirs")
	assert_true(session.hand_over(visitor))
	assert_eq(session.run.gold, village.start_gold + visitor.price)
	assert_null(session.run.job)
	assert_does_not_have(session.run.inside, visitor)


func test_one_job_at_a_time() -> void:
	session.let_in()
	session.let_in()
	assert_eq(session.run.first_in_line(), session.run.inside[0])
	assert_false(session.take(session.run.inside[1]), "not their turn")
	assert_true(session.take(session.run.inside[0]))
	assert_string_contains(session.why_not(session.run.inside[1]), "first")
	assert_false(session.take(session.run.inside[1]))
	session.turn_away(session.run.inside[0])
	assert_null(session.run.job, "no can still be said after taking it")
	assert_eq(session.why_not(session.run.inside[0]), "")


func test_candles_burn_down_and_people_leave() -> void:
	session.let_in()
	var visitor := session.run.inside[0]
	session.wait(village.patience_seconds / 2.0)
	assert_almost_eq(session.patience_left(visitor), 0.5, 0.01)
	session.take(visitor)
	assert_eq(session.patience_left(visitor), 1.0, "taking it buys time")
	watch_signals(session)
	session.wait(village.patience_seconds)
	assert_signal_emitted_with_parameters(session, "visitor_left", [visitor])
	assert_signal_emitted(session, "announced")
	assert_null(session.run.job)
	assert_eq(session.run.today.gave_up, 1)
	assert_eq(session.run.today.missed, 0)


func test_the_shop_only_holds_so_many() -> void:
	session.run.queue = VisitorMaker.new(village).make_day(5, 1, village.start_shapes)
	for i in 10:
		session.let_in()
	assert_eq(session.run.inside.size(), village.most_inside)
	assert_false(session.has_room())


func test_breaking_the_rule_costs_more_than_it_brings() -> void:
	_play_day(func(_visitor: ShopOrder) -> bool: return true)
	session.close_shop()
	assert_eq(session.run.today.rules_broken, 1)
	assert_eq(session.run.today.missed, 0)
	for visitor in VisitorMaker.new(village).make_day(1, 7, village.start_shapes):
		assert_lt(visitor.price, village.rules[0].fine)
	assert_eq(
		session.run.gold, village.start_gold + session.run.today.earned - session.run.today.fines
	)


func test_turning_everybody_away_is_noted() -> void:
	_play_day(func(_visitor: ShopOrder) -> bool: return false)
	assert_eq(session.run.today.turned_away, 4)
	assert_eq(session.run.today.missed, 3)


func test_the_shop_stays_open_until_everybody_has_been() -> void:
	assert_false(session.can_close())
	session.close_shop()
	assert_true(session.is_shop_open())
	_play_day(_keeps_the_rule)
	assert_true(session.can_close())
	session.close_shop()
	assert_false(session.is_shop_open())


func test_people_can_reach_everything() -> void:
	var shop := TownPaths.new(village.shop_ground, [])
	var places: Array[Vector2] = [
		ShopStage.BY_THE_TABLE,
		ShopStage.BY_THE_SHELF,
		ShopStage.BEFORE_COUNTER,
		ShopStage.BEHIND_COUNTER,
		ShopStage.START
	]
	for spot in ShopStage.SPOTS + places:
		assert_true(shop.can_stand(spot), str(spot))
		assert_not_null(shop.route(ShopStage.DOORSTEP, spot), str(spot))
	var ground := TownPaths.new(village.ground, [])
	var art: ShopArt = load("res://village/content/shop_art.tres")
	for place in village.places:
		assert_true(ground.can_stand(place.position), place.display_name)
		assert_not_null(ground.route(art.shop_door, place.position), place.display_name)


func test_places_open_one_after_another_and_the_merchant_once_a_week() -> void:
	var open := func(day: int) -> Array:
		return (
			village
			. places
			. filter(func(p: VillagePlace) -> bool: return p.is_open_on(day))
			. map(func(p: VillagePlace) -> String: return p.id)
		)
	assert_eq(open.call(1).size(), 2)
	assert_has(open.call(2), "smith")
	assert_has(open.call(3), "garrison")
	for day: int in [4, 11, 18]:
		assert_has(open.call(day), "merchant")
	for day: int in [3, 5, 10, 12]:
		assert_does_not_have(open.call(day), "merchant")


func test_shopping_and_learning_in_the_evening() -> void:
	_to_evening()
	var peddler := _place(&"peddler")
	session.run.gold = 60
	var ruby := session.bench.reagent_count(peddler.stock[0].goods.reagent)
	assert_true(session.buy(peddler, 0))
	assert_eq(session.bench.reagent_count(peddler.stock[0].goods.reagent), ruby + 1)
	assert_eq(session.run.gold, 60 - peddler.stock[0].price)
	var smith := _place(&"smith")
	assert_true(session.buy(smith, 0))
	assert_eq(session.bench.item_count(smith.stock[0].goods), 1)
	var lesson := _place(&"library").lessons[0]
	assert_false(session.learn(lesson), "too dear now")
	session.run.gold = lesson.price
	assert_true(session.learn(lesson))
	assert_eq(session.run.gold, 0)
	assert_false(session.learn(lesson), "only once")


func test_somebody_without_an_item_needs_one_from_the_smith() -> void:
	var visitor := _visitor_without_item()
	session.run.inside.append(visitor)
	assert_string_contains(session.why_not(visitor), "smith")
	assert_false(session.take(visitor))
	session.run.items[visitor.goods.id] = 1
	assert_true(session.take(visitor))
	assert_eq(session.bench.enchant(visitor, _design(visitor.shape)), "")
	assert_eq(session.bench.item_count(visitor.goods), 0)


func test_turning_away_what_the_shop_does_not_have_is_no_mistake() -> void:
	var visitor := _visitor_without_item()
	session.run.inside.append(visitor)
	session.turn_away(visitor)
	assert_eq(session.run.today.missed, 0)


func test_nobody_gets_stuck_without_reagents() -> void:
	_to_evening()
	session.run.gold = 0
	for id in session.run.reagents:
		session.run.reagents[id] = 0
	watch_signals(session)
	session.open_next_day()
	assert_signal_emitted(session, "announced")
	assert_gt(session.bench.reagent_count(village.handout.keys()[0]), 0)


func test_half_drawn_work_and_everybody_waiting_are_saved() -> void:
	session.let_in()
	session.let_in()
	var job := session.run.inside[0]
	session.take(job)
	session.wait(5.0)
	session.bench.board_for(job).insert(village.start_reagents.keys()[0])
	var save := VillageSave.new("user://test_village/run.json")
	assert_eq(save.write(session.run), OK)
	var run := save.read()
	assert_eq(run.queue.size(), session.run.queue.size())
	assert_eq(run.inside.size(), 2)
	assert_eq(run.job, run.inside[0])
	assert_eq(run.job.describe(), job.describe())
	assert_eq(run.job.look.body, job.look.body)
	assert_eq(run.job.patience, job.patience)
	assert_eq(run.reagents, session.run.reagents)
	var again := VillageSession.new(village, run)
	assert_eq(again.bench.board_for(run.job).reagents.size(), 1)
	for file in SaveStore.copies(save.path):
		DirAccess.remove_absolute(file)


func test_finished_work_is_saved() -> void:
	session.let_in()
	var job := session.run.inside[0]
	session.take(job)
	session.bench.enchant(job, _design(job.shape))
	session.run.items[&"kettle"] = 2
	var save := VillageSave.new("user://test_village/finished.json")
	assert_eq(save.write(session.run), OK)
	var codec := TownSaveCodec.new(VillageSave.KINDS, VillageSave.NEEDS)
	assert_eq(str(codec.encode(save.read())), str(codec.encode(session.run)))
	for file in SaveStore.copies(save.path):
		DirAccess.remove_absolute(file)


func test_no_save_is_not_an_error() -> void:
	var save := VillageSave.new("user://test_village/none.json")
	assert_false(save.exists())
	assert_null(save.read())


func test_a_week_can_be_played() -> void:
	for day in 7:
		_play_day(_keeps_the_rule)
		assert_true(session.can_close(), "day %d" % (day + 1))
		session.close_shop()
		_go_shopping()
		session.open_next_day()
	assert_eq(session.run.day, 8)
	assert_gt(session.run.shapes.size(), village.start_shapes.size())
	assert_gt(session.run.gold, 100)


func _keeps_the_rule(visitor: ShopOrder) -> bool:
	return not session.breaks_a_rule(visitor)


## Answers everybody, and does what work there is the means for
func _play_day(wants: Callable) -> void:
	while not session.can_close():
		session.let_in()
		var visitor := session.run.inside[0]
		if not wants.call(visitor) or not session.take(visitor):
			session.turn_away(visitor)
			continue
		var stock := session.bench.reagent_stock()
		var design := _design(visitor.shape, visitor.goods.essence, stock)
		if design == null:
			session.turn_away(visitor)
			continue
		session.bench.enchant(visitor, design)
		session.hand_over(visitor)


func _go_shopping() -> void:
	for place in village.places:
		if not session.is_open(place):
			continue
		for lesson in place.lessons:
			session.learn(lesson)
		for i in place.stock.size():
			var goods := place.stock[i].goods
			if goods.reagent != null:
				while session.bench.reagent_count(goods.reagent) < 5 and session.buy(place, i):
					pass
			elif session.bench.item_count(goods) == 0:
				session.buy(place, i)


func _to_evening() -> void:
	_play_day(_keeps_the_rule)
	session.close_shop()


func _place(id: StringName) -> VillagePlace:
	for place in village.places:
		if place.id == id:
			return place
	return null


func _visitor_without_item() -> ShopOrder:
	for order in VisitorMaker.new(village).make_day(3, 1, village.start_shapes):
		if not order.brings_item:
			return order
	return null


func _design(
	shape: EnchantmentShape,
	essence: EssenceDefinition = load("res://enchanting/content/essences/iron.tres"),
	stock: Dictionary[ReagentDefinition, int] = session.bench.reagent_stock()
) -> EnchantingDesign:
	var wish := EnchantingWish.new()
	wish.wanted = [shape]
	return DesignSolver.solve(essence, wish, stock)


func test_comparing_finds_only_what_breaks_a_rule() -> void:
	var who := OrderRule.Fact.GROUP
	var item := OrderRule.Fact.ITEM
	var spell := OrderRule.Fact.ENCHANTMENT
	var rule := OrderRule.Fact.RULE
	var order := ShopOrder.new()
	order.goods = village.items.filter(func(g: GoodsDefinition) -> bool: return g.is_weapon)[0]
	order.shape = village.other_enchantments[0]
	assert_ne(village.find_contradiction(order, who, item), "")
	assert_ne(village.find_contradiction(order, item, rule, village.rules[0].page), "")
	assert_eq(village.find_contradiction(order, item, rule, 0), "", "that page is about others")
	assert_eq(village.find_contradiction(order, who, spell), "", "anybody can have this one")
	assert_eq(village.find_contradiction(order, item, spell), "", "that says nothing about them")
	order.shape = village.weapon_enchantments[0]
	assert_ne(village.find_contradiction(order, spell, who), "")
	order.group = OrderKind.Group.GARRISON
	assert_eq(village.find_contradiction(order, who, item), "")


func test_the_rulebook_lists_every_weapon_and_enchantment_for_them() -> void:
	var text := "\n".join(village.rulebook_pages)
	for goods in village.items:
		assert_eq(("\n" + text + "\n").contains("\n%s\n" % goods.display_name), goods.is_weapon)
	for shape in village.weapon_enchantments:
		assert_string_contains(text, shape.display_name)
