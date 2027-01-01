extends GutTest

## The story tool's document: reading, changing, undoing, and saving only what changed

const WARDING := preload("res://enchanting/content/enchantments/warding.tres")
const WORDS := "Some words for the test."

var document: StoryDocument
var maker: StoryMaker


func before_each() -> void:
	document = StoryCopy.open()
	maker = StoryMaker.new(document)


func test_saving_without_changes_gives_the_same_files() -> void:
	var before := document.files.texts()
	assert_gt(before.size(), 80)
	assert_false(document.is_dirty())
	for thing in document.world.files():
		assert_true(document.files.write(thing), thing.resource_path)
	assert_eq(document.files.texts(), before)


func test_things_point_to_the_same_copies() -> void:
	var world := document.world
	for quest in world.town.quests:
		assert_has(world.people, quest.person)
	for stall in world.town.stalls:
		for visitor in stall.visitors:
			assert_has(world.visitors, visitor)
	assert_ne(world.town, load("res://town/content/town.tres"))


func test_a_changed_word_changes_one_line() -> void:
	var before := document.files.texts()
	var quest := document.world.town.quests[1]
	document.set_value(quest.steps[0], &"words", WORDS)
	assert_eq(document.dirty_files().size(), 1)
	assert_has(document.dirty_files(), quest)
	assert_true(document.save())
	assert_false(document.is_dirty())
	var after := document.files.texts()
	for path in after:
		var changed := _different_lines(before[path], after[path])
		assert_eq(changed, 1 if path == quest.resource_path else 0, path)


func test_undo_gives_back_clean_files() -> void:
	var quest := document.world.town.quests[0]
	document.set_value(quest, &"title", "Another name")
	assert_true(document.is_dirty())
	document.undo()
	assert_false(document.is_dirty())
	document.redo()
	assert_eq(quest.title, "Another name")


func test_typing_is_one_thing_to_undo() -> void:
	var step := document.world.town.quests[0].steps[0]
	var before := step.words
	for i in range(1, WORDS.length()):
		document.set_value(step, &"words", WORDS.left(i))
	document.set_value(step, &"task", "Another field")
	document.undo()
	document.undo()
	assert_eq(step.words, before)
	assert_false(document.can_undo())


func test_lists_are_not_shared_between_undo_steps() -> void:
	var quest := document.world.town.quests[2]
	var steps := quest.steps.duplicate()
	document.move(quest, &"steps", quest.steps[0], 1)
	assert_eq(quest.steps, [steps[1], steps[0]] as Array[QuestStep])
	document.move(quest, &"steps", quest.steps[0], -1)
	assert_eq(document.undo_name(), "Move", "a move past the end is nothing to undo")
	document.undo()
	assert_eq(quest.steps, steps)
	assert_false(document.can_undo())


func test_a_new_quest_is_saved_and_read_again() -> void:
	var quest := maker.add_quest("A test quest!", Vector2(850, 940))
	assert_eq(quest.id, &"a_test_quest")
	assert_true(quest.is_draft)
	document.set_value(quest, &"person", document.world.people[3])
	var choice := quest.steps[0].choices[0]
	choice.marks = [&"tested"]
	document.set_value(choice, &"teaches", WARDING)
	var wanted := WantedGoods.new()
	wanted.kinds = [GoodsDefinition.Kind.RING]
	wanted.wish = EnchantingWish.new()
	wanted.wish.wanted = [WARDING]
	document.set_value(choice, &"wanted", wanted)
	assert_eq(document.dirty_files().size(), 2, "the quest and the town's list")
	assert_true(document.save())
	var text := FileAccess.get_file_as_string(quest.resource_path)
	assert_false("uid=" in text)
	_assert_same_after_reading()


func test_a_new_quest_never_takes_a_used_file_or_id() -> void:
	var first := maker.add_quest("Bridge", Vector2.ZERO)
	var second := maker.add_quest("Bridge", Vector2.ZERO)
	assert_eq(first.id, &"bridge_2")
	assert_eq(second.id, &"bridge_3")
	assert_ne(first.resource_path, second.resource_path)
	assert_ne(first.resource_path, document.world.town.quests[0].resource_path)


func test_deleting_and_undoing_after_saving() -> void:
	var before := document.files.texts()
	var quest := document.world.town.quests[1]
	maker.delete_quest(quest)
	assert_true(document.save())
	assert_false(FileAccess.file_exists(quest.resource_path))
	document.undo()
	assert_true(document.is_dirty())
	assert_true(document.save())
	assert_eq(document.files.texts(), before)


func test_deleting_a_visitor_takes_them_off_the_stalls() -> void:
	var visitor := document.world.town.stalls[0].visitors[0]
	maker.delete_visitor(visitor)
	assert_does_not_have(document.world.town.stalls[0].visitors, visitor)
	assert_does_not_have(document.world.visitors, visitor)
	document.undo()
	assert_eq(document.world.town.stalls[0].visitors[0], visitor)
	assert_false(document.is_dirty())


func test_people_in_use_cannot_be_deleted() -> void:
	var person := document.world.town.quests[0].person
	assert_false(maker.delete_person(person))
	var nobody := maker.add_person("Test Person")
	assert_true(maker.delete_person(nobody))


func test_a_copy_has_parts_of_its_own() -> void:
	var quest := document.world.town.quests[1]
	var copy := maker.copy_quest(quest)
	assert_ne(copy.id, quest.id)
	assert_ne(copy.steps[0], quest.steps[0])
	assert_ne(copy.steps[0].choices[0].wanted, quest.steps[0].choices[0].wanted)
	assert_eq(copy.person, quest.person)
	assert_eq(copy.steps[0].choices[0].wanted.goods, quest.steps[0].choices[0].wanted.goods)
	document.save()
	_assert_same_after_reading()


func test_renaming_a_mark_everywhere() -> void:
	var count := StoryMarks.effects(document.world, &"bridge").size()
	assert_gt(count, 3)
	StoryMarks.rename(document, &"bridge", &"the_bridge_stands")
	assert_eq(StoryMarks.effects(document.world, &"bridge").size(), 0)
	assert_eq(StoryMarks.effects(document.world, &"the_bridge_stands").size(), count)
	assert_eq(StoryMarks.setters(document.world, &"the_bridge_stands").size(), 1)
	document.undo()
	assert_false(document.is_dirty())


func test_files_changed_by_something_else_are_noticed() -> void:
	assert_false(document.is_changed_outside())
	var path := document.world.town.quests[0].resource_path
	var text := FileAccess.get_file_as_string(path)
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text.replace("The broken bridge", "Changed outside"))
	file.close()
	assert_true(document.is_changed_outside())
	assert_true(document.load_all())
	assert_eq(document.world.town.quests[0].title, "Changed outside")
	assert_false(document.is_changed_outside())


## Does all sorts of things in a random order, then goes all the way back and forward again
func test_many_changes_undo_and_redo_exactly() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var start := _everything()
	for i in 120:
		_change_something(rng)
	var end := _everything()
	assert_ne(start, end)
	while document.can_undo():
		document.undo()
	assert_eq(_everything(), start)
	assert_false(document.is_dirty())
	while document.can_redo():
		document.redo()
	assert_eq(_everything(), end)
	assert_true(document.save())
	_assert_same_after_reading()


func _change_something(rng: RandomNumberGenerator) -> void:
	var quests := document.world.town.quests
	if quests.is_empty():
		maker.add_quest("Test", Vector2(rng.randi_range(0, 900), 900))
		return
	var quest := quests[rng.randi_range(0, quests.size() - 1)]
	var step: QuestStep = quest.steps.pick_random() if not quest.steps.is_empty() else null
	match rng.randi_range(0, 11):
		0:
			maker.add_quest("Test %d" % rng.randi_range(0, 3), Vector2(850, 900))
		1:
			maker.copy_quest(quest)
		2:
			maker.delete_quest(quest)
		3:
			maker.add_step(quest)
		4:
			if step != null:
				document.move(quest, &"steps", step, 1)
		5:
			if step != null:
				maker.copy_choice(step, maker.add_choice(step))
		6:
			if step != null:
				document.remove(quest, &"steps", step)
		7:
			document.set_value(quest, &"rumour", str(rng.randi()))
		8:
			maker.copy_visitor(document.world.visitors[rng.randi_range(0, 40)])
		9:
			maker.delete_visitor(document.world.visitors[rng.randi_range(0, 40)])
		10:
			maker.add_patch(document.world.town.map, Vector2(500, 500), &"bridge", true)
		11:
			StoryMarks.rename(document, &"bridge", &"other")


func _everything() -> String:
	var out: PackedStringArray = []
	for thing in document.world.files():
		out.append(thing.resource_path)
		out.append(StorySnapshot.text_of(thing))
	return "\n".join(out)


## Files are read in order of their names, so the lists beside the town are compared by path
func _assert_same_after_reading() -> void:
	var now: Dictionary[String, String] = {}
	for thing in document.world.files():
		now[thing.resource_path] = StorySnapshot.text_of(thing)
	assert_true(document.load_all())
	var again: Dictionary[String, String] = {}
	for thing in document.world.files():
		again[thing.resource_path] = StorySnapshot.text_of(thing)
	assert_eq(again, now)
	assert_false(document.is_dirty())


func _different_lines(before: String, after: String) -> int:
	var old := before.split("\n")
	var new := after.split("\n")
	if old.size() != new.size():
		return absi(old.size() - new.size()) + 100
	var out := 0
	for i in old.size():
		if old[i] != new[i]:
			out += 1
	return out
