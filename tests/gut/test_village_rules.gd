extends GutTest

## The village opening's rules and content, without the screen: who comes, the weapon rule,
## enchanting, handing over, the evenings and saving

const LUCKS := 12
const DAYS := 9
const PLENTY := 9

var village: VillageDefinition = load("res://village/content/village.tres")
var session: VillageSession


func before_each() -> void:
	session = VillageSession.new(village, null, 7)


func test_day_one_teaches_the_rule() -> void:
	var broken := 0
	for order in session.run.queue:
		broken += int(session.breaks_a_rule(order))
		assert_true(order.brings_item, "nobody asks for an item before there is a smith")
	assert_eq(session.run.queue.size(), 4)
	assert_eq(broken, 1)


func test_every_order_can_be_made_and_every_day_has_work() -> void:
	var maker := VisitorMaker.new(village)
	var all: Array[EnchantmentShape] = []
	all.append_array(village.weapon_enchantments)
	all.append_array(village.other_enchantments)
	var stock: Dictionary[ReagentDefinition, int] = {}
	for reagent in village.start_reagents:
		stock[reagent] = PLENTY
	var checked: Dictionary[String, bool] = {}
	for day in range(1, DAYS):
		for luck in range(1, LUCKS):
			for known: Array[EnchantmentShape] in [village.start_shapes, all]:
				var orders := maker.make_day(day, luck, known)
				assert_true(
					orders.any(func(o: ShopOrder) -> bool: return not session.breaks_a_rule(o))
				)
				for order in orders:
					assert_has(known, order.shape)
					checked[order.describe()] = _can_be_made(order, stock, checked)
	for what in checked:
		assert_true(checked[what], what + " can be made")
	assert_gt(checked.size(), 20)


func test_the_same_luck_brings_the_same_people() -> void:
	var maker := VisitorMaker.new(village)
	var words := func(o: ShopOrder) -> String: return o.person_name + o.words
	var first := maker.make_day(3, 5, village.start_shapes).map(words)
	assert_eq(maker.make_day(3, 5, village.start_shapes).map(words), first)
	assert_ne(maker.make_day(3, 6, village.start_shapes).map(words), first)


func test_nobody_looks_like_anybody_else_on_one_day() -> void:
	var maker := VisitorMaker.new(village)
	for luck in range(1, LUCKS):
		var looks := maker.make_day(5, luck, village.start_shapes).map(
			func(o: ShopOrder) -> VisitorLook: return o.look
		)
		for i in looks.size():
			for j in i:
				assert_false(looks[i].is_same_person(looks[j]))


func test_the_weapon_rule() -> void:
	var rule := village.rules[0] as WeaponRule
	var mending: EnchantmentShape = load("res://enchanting/content/enchantments/mending.tres")
	var order := ShopOrder.new()
	order.goods = load("res://village/content/items/bucket.tres")
	order.shape = mending
	assert_false(rule.is_broken_by(order), "a villager's bucket")
	order.shape = rule.weapon_enchantments[0]
	assert_true(rule.is_broken_by(order), "a weapon's enchantment on a villager's bucket")
	order.goods = load("res://village/content/items/sword.tres")
	order.shape = mending
	assert_true(rule.is_broken_by(order), "a villager's sword")
	order.group = OrderKind.Group.GARRISON
	assert_false(rule.is_broken_by(order), "a garrison sword")


func test_an_order_from_door_to_pay() -> void:
	session.call_next()
	var order := session.visitor
	assert_true(session.is_deciding())
	session.take_order()
	assert_eq(session.run.orders, [order])
	assert_null(session.visitor)
	assert_ne(
		session.bench.enchant(order, _design(village.weapon_enchantments[0])), "", "wrong one"
	)
	assert_false(order.is_finished())
	var before := session.bench.reagent_count(session.bench.reagents()[0])
	assert_eq(session.bench.enchant(order, _design(order.shape)), "")
	assert_lt(session.bench.reagent_count(session.bench.reagents()[0]), before)
	session.call_next()
	assert_eq(session.visitor, order, "whoever ordered it comes before anybody new")
	assert_true(session.hand_over(order))
	assert_eq(session.run.gold, village.start_gold + order.price)
	assert_eq(session.run.orders.size(), 0)


func test_taking_everything_costs_more_than_it_brings() -> void:
	_play_day(func(_order: ShopOrder) -> bool: return true)
	session.close_shop()
	assert_eq(session.run.today.rules_broken, 1)
	assert_eq(session.run.today.missed, 0)
	for order in session.run.orders + session.run.queue:
		assert_lt(order.price, village.rules[0].fine)
	assert_eq(
		session.run.gold, village.start_gold + session.run.today.earned - session.run.today.fines
	)


func test_turning_everybody_away_is_noted() -> void:
	_play_day(func(_order: ShopOrder) -> bool: return false)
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


func test_an_order_without_an_item_needs_one_from_the_smith() -> void:
	var order := _order_without_item()
	assert_not_null(order)
	session.run.orders.append(order)
	assert_false(session.bench.has_item_for(order))
	assert_ne(session.bench.enchant(order, _design(order.shape)), "")
	session.run.items[order.goods.id] = 1
	assert_eq(session.bench.enchant(order, _design(order.shape)), "")
	assert_eq(session.bench.item_count(order.goods), 0)


func test_nobody_gets_stuck_without_reagents() -> void:
	_to_evening()
	session.run.gold = 0
	for id in session.run.reagents:
		session.run.reagents[id] = 0
	watch_signals(session)
	session.open_next_day()
	assert_signal_emitted(session, "announced")
	assert_gt(session.bench.reagent_count(village.handout.keys()[0]), 0)


func test_half_drawn_work_and_everything_else_is_saved() -> void:
	session.call_next()
	session.take_order()
	session.call_next()
	var order := session.run.orders[0]
	session.bench.board_for(order).insert(village.start_reagents.keys()[0])
	var save := VillageSave.new("user://test_village/run.json")
	assert_eq(save.write(session.run), OK)
	var run := save.read()
	assert_eq(run.queue.size(), session.run.queue.size())
	assert_eq(run.orders[0].describe(), order.describe())
	assert_eq(run.orders[0].look.body, order.look.body)
	assert_eq(run.reagents, session.run.reagents)
	var again := VillageSession.new(village, run)
	assert_eq(again.bench.board_for(run.orders[0]).reagents.size(), 1)
	again.call_next()
	assert_eq(again.visitor.person_name, session.visitor.person_name, "the same one waits")
	for file in SaveStore.copies(save.path):
		DirAccess.remove_absolute(file)


func test_the_evening_and_finished_work_are_saved() -> void:
	_play_day(_keeps_the_rule)
	session.close_shop()
	var left_over := _order_without_item()
	left_over.design = _design(left_over.shape)
	session.run.orders.append(left_over)
	session.run.items[&"kettle"] = 2
	var save := VillageSave.new("user://test_village/evening.json")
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


func _keeps_the_rule(order: ShopOrder) -> bool:
	return not session.breaks_a_rule(order)


## Answers everybody, does what work there is the means for, and hands it over
func _play_day(wants: Callable) -> void:
	for turn in 60:
		session.call_next()
		if session.visitor == null:
			return
		if session.is_collecting():
			session.hand_over(session.visitor)
			continue
		if wants.call(session.visitor) and not session.is_cord_full():
			session.take_order()
		else:
			session.turn_away()
		for order in session.run.orders:
			if not order.is_finished() and session.bench.has_item_for(order):
				var design := _design(
					order.shape, order.goods.essence, session.bench.reagent_stock()
				)
				if design != null:
					session.bench.enchant(order, design)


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
			for order in session.run.orders:
				if order.goods == goods and not session.bench.has_item_for(order):
					session.buy(place, i)


func _to_evening() -> void:
	_play_day(_keeps_the_rule)
	session.close_shop()


func _place(id: StringName) -> VillagePlace:
	for place in village.places:
		if place.id == id:
			return place
	return null


func _order_without_item() -> ShopOrder:
	for order in VisitorMaker.new(village).make_day(3, 1, village.start_shapes):
		if not order.brings_item:
			return order
	return null


func _can_be_made(
	order: ShopOrder, stock: Dictionary[ReagentDefinition, int], known: Dictionary[String, bool]
) -> bool:
	if known.has(order.describe()):
		return known[order.describe()]
	return _design(order.shape, order.goods.essence, stock) != null


func _design(
	shape: EnchantmentShape,
	essence: EssenceDefinition = load("res://enchanting/content/essences/iron.tres"),
	stock: Dictionary[ReagentDefinition, int] = session.bench.reagent_stock()
) -> EnchantingDesign:
	var wish := EnchantingWish.new()
	wish.wanted = [shape]
	return DesignSolver.solve(essence, wish, stock)
