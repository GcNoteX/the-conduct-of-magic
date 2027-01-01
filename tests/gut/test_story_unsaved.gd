extends GutTest

## What the story tool keeps of unsaved work, and how it comes back

var document: StoryDocument


func before_each() -> void:
	document = StoryCopy.open()


func test_what_is_not_saved_comes_back() -> void:
	var town := document.world.town
	var old := town.quests[0]
	document.set_value(old.steps[0], &"words", "Not saved.", "They say")
	document.set_value(old, &"position", Vector2(700, 1300), "Where")
	var maker := StoryMaker.new(document)
	var person := maker.add_person("Test person")
	var made := maker.add_quest("Test quest", Vector2(700, 1300))
	document.set_value(made, &"person", person)
	document.set_value(made.steps[0].choices[0], &"marks", [&"tested"] as Array[StringName])
	var visitor := maker.add_visitor(person, town.stalls.duplicate())
	var patch := maker.add_patch(town.patches[0].texture, Vector2(500, 500), &"tested", false)
	maker.delete_visitor(town.stalls[0].visitors[0])
	var expected := _texts(document)
	StoryUnsaved.keep(document)

	var again := StoryDocument.new(StoryFiles.new(StoryCopy.FOLDER))
	again.load_all()
	var told := StoryUnsaved.bring_back(again)
	assert_string_contains(told, "Test quest")
	assert_false("changed since" in told)
	assert_eq(_texts(again), expected)
	assert_eq(again.deleted_paths(), document.deleted_paths())
	var quest: QuestDefinition = again.world.town.quests.back()
	assert_eq(quest.person, again.world.people.back(), "the same copy, not another")
	assert_eq(again.world.town.patches.back().display_name, patch.display_name)
	assert_true(again.world.visitors.any(func(v: VisitorNeed) -> bool: return v.id == visitor.id))

	assert_true(again.save())
	StoryUnsaved.keep(again)
	assert_eq(StoryUnsaved.bring_back(_reopened()), "", "nothing is kept once it's saved")
	assert_eq(_texts(_reopened()), expected)


func test_bringing_back_is_one_thing_to_undo() -> void:
	document.set_value(document.world.town.quests[0], &"title", "Not saved", "Name")
	StoryUnsaved.keep(document)
	var again := _reopened()
	StoryUnsaved.bring_back(again)
	again.undo()
	assert_false(again.is_dirty())
	assert_false(again.can_undo())


func test_bringing_back_says_if_a_file_changed_since() -> void:
	var quest := document.world.town.quests[0]
	document.set_value(quest, &"title", "Not saved", "Name")
	StoryUnsaved.keep(document)
	var other := _reopened()
	other.set_value(other.world.town.quests[0], &"title", "From elsewhere", "Name")
	assert_true(other.save())
	assert_string_contains(
		StoryUnsaved.bring_back(_reopened()), quest.resource_path.get_file() + " changed"
	)


func test_a_spoiled_file_of_unsaved_words_does_no_harm() -> void:
	DirAccess.make_dir_recursive_absolute(StoryUnsaved.FOLDER)
	for text: String in ["", "{", "[1, 2]", '{"things": []}']:
		var file := FileAccess.open(StoryUnsaved.path_for(StoryCopy.FOLDER), FileAccess.WRITE)
		file.store_string(text)
		file.close()
		assert_eq(StoryUnsaved.bring_back(document), "")
	assert_false(document.is_dirty())


## Every kind of thing there is can be written down and read back without a difference
func test_everything_in_the_story_survives_being_kept() -> void:
	for thing in document.world.files():
		var copy := StoryMaker.copy_of(thing)
		var here: Dictionary[String, Resource] = {}
		for file in document.world.files():
			here[file.resource_path] = file
		var kept: Dictionary = str_to_var(var_to_str(StoryUnsaved._written(thing, true)))
		for property in StorySnapshot.stored_properties(thing):
			copy.set(property, StoryUnsaved._read(kept.says[property], copy.get(property), here))
		assert_eq(StorySnapshot.text_of(copy), StorySnapshot.text_of(thing), thing.resource_path)


func _reopened() -> StoryDocument:
	var out := StoryDocument.new(StoryFiles.new(StoryCopy.FOLDER))
	out.load_all()
	return out


func _texts(of: StoryDocument) -> Dictionary[String, String]:
	var out: Dictionary[String, String] = {}
	for thing in of.world.files():
		out[thing.resource_path] = StorySnapshot.text_of(thing)
	return out
