extends GutTest

## The story tool itself, opened on a copy of the story files and used through its pages

const WRITER := preload("res://tools/story_writer/story_writer.tscn")

var _writer: StoryWriter


func before_each() -> void:
	StoryCopy.make()
	_writer = WRITER.instantiate()
	_writer.folder = StoryCopy.FOLDER
	add_child_autofree(_writer)
	await wait_physics_frames(2)


func test_every_tab_opens() -> void:
	for tab: StoryWriter.Tab in StoryWriter.TAB_NAMES:
		_writer.show_tab(tab)
		await wait_physics_frames(2)
		assert_eq(_showing(), [_pages()[tab]])


func test_opening_and_looking_around_changes_nothing() -> void:
	for tab: StoryWriter.Tab in StoryWriter.TAB_NAMES:
		_writer.show_tab(tab)
		await wait_physics_frames(2)
	assert_false(_writer.is_dirty())
	assert_false(_writer.desk.document.can_undo())


func test_typing_in_a_field_writes_and_undo_shows_the_old_words() -> void:
	var quest := _writer.desk.world().town.quests[0]
	_writer.go_to(quest)
	await wait_physics_frames(2)
	var field := _text_field(quest.steps[0], &"words")
	var before := quest.steps[0].words
	field.text = "Testing."
	field.text_changed.emit()
	assert_eq(quest.steps[0].words, "Testing.")
	assert_true(_writer.is_dirty())
	_writer.desk.document.undo()
	await wait_physics_frames(2)
	assert_eq(quest.steps[0].words, before)
	assert_eq(_text_field(quest.steps[0], &"words").text, before)
	assert_false(_writer.is_dirty())


func test_playing_a_quest_shows_the_real_panel_and_changes_nothing() -> void:
	for quest in _writer.desk.world().town.quests:
		_writer.play(quest)
		await wait_physics_frames(2)
		var panels := _writer.find_children("*", "QuestPanel", true, false)
		assert_eq(panels.size(), 1, quest.title)
		_writer.desk.close_sheet()
		await wait_physics_frames(2)
	assert_false(_writer.is_dirty())


func _showing() -> Array:
	return _pages().filter(func(page: Control) -> bool: return page.visible)


func _pages() -> Array:
	return _writer.find_children("*", "StoryPage", true, false)


func _text_field(thing: Resource, property: StringName) -> TextEdit:
	for view: Node in _writer.find_children("*", "StoryTextView", true, false):
		if view.thing == thing and view.field.property == property:
			return view.find_children("*", "TextEdit", true, false)[0]
	return null
