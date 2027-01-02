extends GutTest

## What the story tool finds wrong, how it lays out cause and effect, and trying things out

const TEMPERING := preload("res://enchanting/content/enchantments/tempering.tres")
const WARDING := preload("res://enchanting/content/enchantments/warding.tres")
const TRY_IT := preload("res://tools/story_writer/try_it.gd")

var document: StoryDocument
var maker: StoryMaker
var checker: StoryChecker


func before_all() -> void:
	StoryCopy.make()


func before_each() -> void:
	document = StoryDocument.new(StoryFiles.new(StoryCopy.FOLDER))
	document.load_all()
	maker = StoryMaker.new(document)
	checker = StoryChecker.new(document.world)


func test_the_story_as_it_is_has_no_serious_problems() -> void:
	var texts := checker.check().filter(_is_serious).map(_text_of)
	assert_eq(texts, [])


func test_missing_words_and_people() -> void:
	var quest := _live_quest()
	_assert_found(quest, &"person", "Nobody is in it")
	_assert_found(quest, &"rumour", "rumour")
	_assert_found(quest.steps[0], &"words", "Step 1 has no words")
	_assert_found(quest.steps[0].choices[0], &"label", "button is empty")
	quest.steps[0].choices.clear()
	_assert_found(quest.steps[0], &"choices", "stuck")
	quest.steps.clear()
	_assert_found(quest, &"steps", "no steps")


func test_drafts_are_not_serious() -> void:
	var quest := _live_quest()
	assert_true(checker.check().any(_is_serious))
	quest.is_draft = true
	assert_false(checker.check().any(_is_serious))


func test_places_nobody_can_reach() -> void:
	var quest := _live_quest()
	quest.position = Vector2(1560, 800)
	_assert_found(quest, &"position", "blocked")
	quest.position = Vector2(850, 940)
	assert_eq(_found(quest, &"position"), "")


func test_things_nobody_can_make() -> void:
	var choice := _live_quest().steps[0].choices[0]
	choice.wanted = WantedGoods.new()
	_assert_found(choice, &"wanted", "doesn’t say what")
	choice.wanted.goods = _goods(&"timber")
	assert_eq(_found(choice, &"wanted"), "")
	choice.wanted.count = 999
	_assert_found(choice, &"wanted", "won’t fit")
	choice.wanted = WantedGoods.new()
	choice.wanted.wish = EnchantingWish.new()
	choice.wanted.wish.wanted = document.world.shapes + document.world.shapes
	_assert_found(choice, &"wanted", "Nobody can make this")
	choice.wanted.wish.wanted = [WARDING]
	assert_eq(_found(choice, &"wanted"), "")
	for place in document.world.town.places:
		place.lessons = []
	_assert_found(choice, &"wanted", "Nobody teaches Warding")


func test_an_enchantment_learned_too_late() -> void:
	var tower := document.world.town.quests[2]
	assert_eq(tower.id, &"tower")
	var choice := tower.steps[0].choices[0]
	choice.wanted.wish.wanted = [TEMPERING]
	_assert_found(choice, &"wanted", "only learned later")


func test_marks_nobody_sets_or_that_can_never_be() -> void:
	var quest := _live_quest()
	quest.needs_finished = &"never_done"
	_assert_found(quest, &"needs_finished", "no quest does that")
	quest.steps[0].choices[0].marks = [&"never_done"]
	_assert_found(quest, &"needs_finished", "can never happen")
	quest.needs_finished = &"bridge"
	assert_eq(_found(quest, &"needs_finished"), "")
	document.world.town.quests[0].is_draft = true
	_assert_found(quest, &"needs_finished", "only a draft does")


func test_the_same_id_twice() -> void:
	document.world.people[1].id = document.world.people[0].id
	_assert_found(document.world.people[1], &"id", "same id")


func test_missing_pictures() -> void:
	document.world.town.quests[0].person.portrait = null
	_assert_found(document.world.town.quests[0].person, &"portrait", "portrait")
	document.world.town.patches[0].texture = null
	_assert_found(document.world.town.patches[0], &"texture", "missing")
	var visitor := document.world.visitors[0]
	visitor.person.figure = null
	_assert_found(visitor, &"person", "no picture")


func test_visitors_who_never_come() -> void:
	var visitor := maker.add_visitor(document.world.people[0], [])
	visitor.parts = 0
	_assert_found(visitor, &"stalls", "no stall")
	_assert_found(visitor, &"parts", "no time of day")
	_assert_found(visitor, &"wanted", "which enchantment")


## The tool works out heights without the panel, so they have to agree with the real one
func test_long_words_are_measured_like_the_real_panel() -> void:
	var quest := document.world.town.quests[3]
	var step := quest.steps[1]
	for count: int in [3, 12]:
		step.words = "The river is high and the road is long. ".repeat(count * 3)
		var panel := QuestPanel.new()
		panel.theme = CandlelitStyles.THEME
		add_child_autofree(panel)
		quest.steps = [step]
		panel.open(TownSession.new(document.world.town, null, 1), quest)
		await wait_process_frames(3)
		assert_almost_eq(StoryTextFit.step_height(quest, step), panel.size.y, 30.0)
	_assert_found(step, &"words", "too long")


func test_cause_and_effect() -> void:
	var quest := _live_quest()
	quest.needs_finished = &"bridge"
	quest.steps[0].choices[0].marks = [&"tested"]
	var graph := StoryGraph.new(document.world)
	var first := _box_of(graph, document.world.town.quests[0])
	var second := _box_of(graph, quest)
	assert_gt(second.area.position.x, first.area.end.x, "what comes later is further right")
	assert_has(graph.joined_to(first), second)
	for a in graph.boxes:
		for b in graph.boxes:
			assert_true(a == b or not a.area.intersects(b.area), "%s, %s" % [a.text, b.text])


func test_quests_waiting_for_each_other_still_show() -> void:
	var a := _live_quest()
	var b := _live_quest()
	a.needs_finished = &"b_done"
	b.needs_finished = &"a_done"
	a.steps[0].choices[0].marks = [&"a_done"]
	b.steps[0].choices[0].marks = [&"b_done"]
	var graph := StoryGraph.new(document.world)
	assert_not_null(_box_of(graph, a))
	assert_not_null(_box_of(graph, b))


func test_drafts_stay_out_of_the_game() -> void:
	var town := document.world.town
	var session := TownSession.new(town, null, 1)
	assert_has(session.quest_people(), town.quests[0])
	town.quests[0].is_draft = true
	assert_does_not_have(session.quest_people(), town.quests[0])
	assert_ne(session.quests.next_unmet(), town.quests[0])


func test_trying_any_quest_or_visitor_starts_ready() -> void:
	for quest in document.world.town.quests:
		var trial := StoryTrial.new(document.world, quest)
		assert_true(trial.session.is_at(quest.position), quest.id)
		var log := trial.session.quests
		while not log.is_done(quest):
			assert_true(log.is_ready(quest), quest.id)
			log.choose(quest, log.step_of(quest).choices.back())
	for visitor in document.world.visitors:
		var trial := StoryTrial.new(document.world, visitor)
		var bag := trial.session.run.bag.contents
		assert_true(bag.any(visitor.wanted.is_met_by), visitor.id)


func test_trying_in_the_real_town() -> void:
	var quest := load("res://town/content/quests/fever.tres") as QuestDefinition
	quest.is_draft = true
	assert_true(StoryTrial.write_plan(quest))
	var host: Node = TRY_IT.new()
	add_child_autofree(host)
	var screen := host.get_child(0) as TownScreen
	assert_false(screen.saves_progress)
	assert_false(quest.is_draft, "a draft can be tried")
	assert_true(screen.session.is_at(quest.position))
	assert_true(screen.session.quests.is_ready(quest))
	assert_has(screen.session.quest_people(), quest)


func test_fields_nobody_listed_show_by_themselves() -> void:
	var reagent := document.world.reagents[0]
	var names := StoryFields.more(reagent).map(func(f: StoryField) -> StringName: return f.property)
	for expected: StringName in [&"display_name", &"icon", &"summary"]:
		assert_has(names, expected)
	for thing in document.world.files():
		for field in StoryFields.of(thing):
			if field.kind != StoryField.Kind.STALLS:
				assert_true(field.property in thing, field.property)


func test_words_become_ids_and_quotes_curl() -> void:
	assert_eq(StoryMarks.id_from("  The bell's mended! "), &"the_bells_mended")
	assert_eq(StoryMarks.words_of(&"farms_helped"), "Farms helped")
	assert_eq(StoryTyping.curl_quotes('"Don\'t," she said.'), "“Don’t,” she said.")
	assert_eq(StoryTyping.curl_quotes("Get 'em 'gone' "), "Get ’em ‘gone’ ")


func _live_quest() -> QuestDefinition:
	var out := maker.add_quest("Test", Vector2(850, 940))
	out.is_draft = false
	return out


func _goods(id: StringName) -> GoodsDefinition:
	for goods in document.world.goods:
		if goods.id == id:
			return goods
	return null


func _box_of(graph: StoryGraph, thing: Resource) -> StoryGraph.Box:
	for box in graph.boxes:
		if box.kind == StoryGraph.Kind.QUEST and box.target == thing:
			return box
	return null


func _found(thing: Resource, property: StringName) -> String:
	for problem in checker.check():
		if problem.thing == thing and problem.property == property:
			return problem.text
	return ""


func _assert_found(thing: Resource, property: StringName, words: String) -> void:
	assert_string_contains(_found(thing, property), words)


func _is_serious(problem: StoryProblem) -> bool:
	return problem.is_serious()


func _text_of(problem: StoryProblem) -> String:
	return "%s: %s" % [StoryWorld.title_of(problem.home), problem.text]
