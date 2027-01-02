extends GutTest

## Who comes to the shop in the village: that everybody can be helped, and the weapon rule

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


func _can_be_made(
	order: ShopOrder, stock: Dictionary[ReagentDefinition, int], known: Dictionary[String, bool]
) -> bool:
	if known.has(order.describe()):
		return known[order.describe()]
	return _design(order.shape, order.goods.essence, stock) != null


func _design(
	shape: EnchantmentShape, essence: EssenceDefinition, stock: Dictionary[ReagentDefinition, int]
) -> EnchantingDesign:
	var wish := EnchantingWish.new()
	wish.wanted = [shape]
	return DesignSolver.solve(essence, wish, stock)
