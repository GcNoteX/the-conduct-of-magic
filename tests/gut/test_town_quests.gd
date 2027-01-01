extends GutTest

## The town prototype's planned quests, and selling to visitors at a stall

const TOWN := preload("res://town/content/town.tres")
const FLAME := preload("res://enchanting/content/enchantments/flaming_blade.tres")
const MENDING := preload("res://enchanting/content/enchantments/mending.tres")
const TEMPERING := preload("res://enchanting/content/enchantments/tempering.tres")

var session: TownSession
var bot: TownBot


func before_each() -> void:
	session = TownSession.new(TOWN, null, 1)
	bot = TownBot.new(session)


func test_every_quest_can_be_finished_each_way() -> void:
	for last_choice in 2:
		for quest in TOWN.quests:
			before_each()
			bot.last_choice = last_choice
			assert_true(bot.finish(quest), "%s, choice %d" % [quest.id, last_choice])
			var last: QuestChoice = session.quests.choices_made(quest).back()
			assert_false(last.marks.is_empty(), "%s leaves something changed" % quest.id)
			assert_false(last.news.is_empty(), "%s says what changed" % quest.id)
			for mark in last.marks:
				assert_true(_is_used(mark), "%s changes something" % mark)


func test_quests_wait_and_happen_once() -> void:
	var bridge := _quest(&"bridge")
	session.advance(TownClock.DAY * 30)
	assert_true(bot.finish(bridge))
	var gold := session.run.gold
	assert_null(session.quests.step_of(bridge))
	session.quests.choose(bridge, bridge.steps[0].choices[0])
	assert_eq(session.run.gold, gold)


func test_the_bridge_is_a_shortcut_once_mended() -> void:
	var tower := _quest(&"tower").position
	var before := session.travel.plan_route(tower).total_minutes()
	bot.finish(_quest(&"bridge"))
	bot.go(TOWN.start)
	assert_lt(session.travel.plan_route(tower).total_minutes(), before * 0.8)


func test_the_tower_teaches_tempering() -> void:
	assert_false(session.knows(TEMPERING))
	bot.finish(_quest(&"tower"))
	assert_true(session.knows(TEMPERING))
	for place in TOWN.places:
		for lesson in place.lessons:
			assert_ne(lesson.shape, TEMPERING, "only the tower has it")


func test_mended_stones_give_free_moonstones() -> void:
	var quest := _quest(&"stones")
	var is_stones := func(p: PlaceDefinition) -> bool: return p.id == &"singing_stones"
	assert_false(session.places().any(is_stones))
	bot.finish(quest)
	var found := session.places().filter(is_stones)
	assert_eq(found.size(), 1)
	assert_true(bot.go(found[0].position))
	var gold := session.run.gold
	session.buy(found[0], 0)
	assert_eq(session.run.bag.count_of(found[0].stock[0].goods), 1)
	assert_eq(session.run.gold, gold)


func test_a_quest_takes_the_least_valuable_thing() -> void:
	_give(&"steel_dagger", [FLAME])
	_give(&"iron_dagger", [FLAME])
	_give(&"iron_dagger", [MENDING])
	var choice := _quest(&"tower").steps[1].choices[0]
	assert_eq(session.quests.thing_for(choice), session.run.bag.contents[1])


func test_every_visitor_wants_something_that_can_be_made() -> void:
	for spot in TOWN.stalls:
		assert_not_null(session.travel.plan_route(spot.position), spot.id)
		for need in spot.visitors:
			var goods := bot._goods_for(need.wanted)
			assert_not_null(goods, need.id)
			var carried := CarriedGoods.create(goods)
			carried.design = bot.design_for(goods, need.wanted.wish.wanted)
			assert_not_null(carried.design, need.id)
			assert_true(need.wanted.is_met_by(carried), need.id)
			assert_not_null(need.person.figure, need.id)
			assert_gt(need.parts, 0, need.id)
			if need.needs_finished != &"":
				assert_true(_is_marked(need.needs_finished), need.id)


func test_offering_the_right_thing_sells_it() -> void:
	var stall := _stall_with(&"ada_watch")
	var gold := session.run.gold
	_give(&"iron_ring", [FLAME])
	_give(&"iron_dagger", [FLAME])
	var dagger := session.run.bag.contents[1]
	assert_false(stall.offer(session.run.bag.contents[0]), "it's not a dagger")
	assert_string_contains(stall.speech, "a dagger")
	var price := stall.price_of(dagger)
	assert_gte(price, TOWN.worth_of(dagger))
	assert_true(stall.offer(dagger))
	assert_eq(session.run.gold, gold + price)
	assert_does_not_have(session.run.bag.contents, dagger)
	assert_eq(stall.phase, StallSession.Phase.LEAVING)
	assert_false(stall.can_write_down)


func test_visitors_give_up_after_two_wrong_things() -> void:
	var stall := _stall_with(&"ada_watch")
	_give(&"iron_dagger", [MENDING])
	var dagger := session.run.bag.contents[0]
	assert_false(stall.offer(dagger))
	assert_eq(stall.speech, stall.visitor.hint)
	assert_eq(stall.phase, StallSession.Phase.TALKING)
	assert_false(stall.offer(dagger))
	assert_eq(stall.phase, StallSession.Phase.LEAVING)
	assert_has(session.run.bag.contents, dagger)


func test_extra_enchantments_count_for_half() -> void:
	var stall := _stall_with(&"rolf_gate")
	_give(&"iron_ring", [FLAME])
	_give(&"iron_ring", [FLAME, MENDING])
	var plain := stall.price_of(session.run.bag.contents[0])
	var both := stall.price_of(session.run.bag.contents[1])
	assert_eq(both - plain, TOWN.shape_worth[MENDING] / 2)


func test_what_was_written_down_is_asked_for_again() -> void:
	var stall := _stall_with(&"ada_watch")
	stall.say_no()
	stall.write_down()
	assert_eq(session.run.requests.size(), 1)
	_give(&"iron_dagger", [FLAME])
	_wait(stall)
	assert_null(stall.request, "not on the same stay")
	session.advance(60.0)
	var again := StallSession.new(session, stall.spot)
	_wait(again)
	assert_eq(again.request, session.run.requests[0])
	var usual := StallSession.new(session, stall.spot)
	usual.visitor = again.visitor
	var dagger := session.run.bag.contents[0]
	assert_gt(again.price_of(dagger), usual.price_of(dagger), "made to order pays more")
	assert_true(again.offer(dagger))
	assert_true(session.run.requests.is_empty())


func test_different_people_come_through_the_day() -> void:
	var spot := TOWN.stalls[1]
	session.run.minutes = TownClock.DAY + 1100.0
	for i in 12:
		var stall := StallSession.new(session, spot)
		_wait(stall)
		if stall.visitor != null:
			assert_true(stall.visitor.parts & VisitorNeed.Part.EVENING > 0, stall.visitor.id)
	session.run.minutes = TownClock.DAY + StallSession.CLOSES
	assert_false(StallSession.new(session, spot).can_wait(), "nobody is out at night")


func test_a_stall_runs_out_of_people() -> void:
	var seen := {}
	var stall := StallSession.new(session, TOWN.stalls[0])
	for i in 60:
		session.run.minutes = TownClock.START
		_wait(stall)
		if stall.visitor == null:
			break
		assert_does_not_have(seen, stall.visitor.person.id, "nobody comes twice")
		seen[stall.visitor.person.id] = true
		stall.say_no()
	assert_true(stall.is_quiet)


func _wait(stall: StallSession) -> void:
	stall.wait()
	while stall.phase == StallSession.Phase.WAITING:
		stall.pass_time(5.0)


## A stall where somebody with a certain need has just come by
func _stall_with(id: StringName) -> StallSession:
	for spot in TOWN.stalls:
		for need in spot.visitors:
			if need.id == id:
				var stall := StallSession.new(session, spot)
				stall.visitor = need
				stall.phase = StallSession.Phase.TALKING
				stall.tries_left = StallSession.TRIES
				session.run.last_seen[need.person.id] = session.run.minutes
				return stall
	return null


func _give(goods_id: StringName, shapes: Array[EnchantmentShape]) -> void:
	for place in TOWN.places:
		for line in place.stock:
			if line.goods.id == goods_id:
				var carried := CarriedGoods.create(line.goods)
				carried.design = bot.design_for(line.goods, shapes)
				session.run.bag.contents.append(carried)
				return


func _quest(id: StringName) -> QuestDefinition:
	for quest in TOWN.quests:
		if quest.id == id:
			return quest
	return null


## Whether anything in the town waits for a mark
func _is_used(mark: StringName) -> bool:
	return (
		TOWN.patches.any(
			func(p: MapPatch) -> bool: return mark in [p.until_finished, p.from_finished]
		)
		or TOWN.places.any(func(p: PlaceDefinition) -> bool: return p.needs_finished == mark)
	)


## Whether any quest leaves a mark
func _is_marked(mark: StringName) -> bool:
	return TOWN.quests.any(
		func(q: QuestDefinition) -> bool:
			return q.steps.any(
				func(s: QuestStep) -> bool:
					return s.choices.any(func(c: QuestChoice) -> bool: return mark in c.marks)
			)
	)
