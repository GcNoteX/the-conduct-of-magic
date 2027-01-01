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


func test_words_come_back_when_the_tool_dies() -> void:
	var quest := _writer.desk.world().town.quests[0]
	_writer.desk.document.set_value(quest.steps[0], &"words", "Testing.", "They say")
	# Only the end of the frame is needed, and nothing is closed
	await wait_process_frames(1)
	var again := _open_another()
	await wait_physics_frames(2)
	assert_eq(again.desk.world().town.quests[0].steps[0].words, "Testing.")
	assert_true(again.is_dirty())
	assert_string_contains(again._told._words.text, quest.title)
	again.save()
	await wait_process_frames(1)
	var last := _open_another()
	assert_false(last._told.visible)
	assert_false(last.desk.document.can_undo())


func test_a_field_reached_with_tab_scrolls_into_view() -> void:
	_writer.size = Vector2(1280, 720)
	_writer.go_to(_writer.desk.world().town.quests[1])
	await wait_process_frames(16)
	var page := _pages()[0] as StoryPage
	for i in 12:
		var next := _writer.get_viewport().gui_get_focus_owner()
		if next == null:
			next = page._title
		next = next.find_next_valid_focus()
		if not page._scroll.is_ancestor_of(next):
			break
		next.grab_focus()
		await wait_process_frames(2)
		assert_true(_is_in_view(page, next), "field %d" % i)


func test_a_new_step_is_in_view_with_the_cursor_in_it() -> void:
	_writer.size = Vector2(1280, 720)
	var quest := _writer.desk.world().town.quests[1]
	_writer.go_to(quest)
	await wait_process_frames(16)
	var page := _pages()[0] as StoryQuestPage
	page._add_new_step(quest)
	await wait_process_frames(16)
	var field := _text_field(quest.steps.back(), &"words")
	assert_true(field.has_focus())
	assert_true(_is_in_view(page, field))


func test_a_warning_goes_once_it_is_put_right_on_another_tab() -> void:
	var quest := _writer.desk.world().town.quests[0]
	var ending: QuestChoice = quest.steps.back().choices[0]
	_writer.go_to(quest)
	var marks: Array[StringName] = [&"tested"]
	_writer.desk.document.set_value(ending, &"marks", marks, "Done for good")
	_writer.desk.check()
	assert_true(_warning_of(ending, &"marks").visible)
	var texture := _writer.desk.world().town.patches[0].texture
	var patch := _writer.desk.maker.add_patch(texture, Vector2(500, 500), &"tested", false)
	_writer.desk.wants_map.emit(patch)
	_writer.desk.check()
	_writer.show_tab(StoryWriter.Tab.QUESTS)
	assert_false(_warning_of(ending, &"marks").visible)


func test_a_name_nobody_knows_can_be_added_from_the_search_field() -> void:
	var added: Array[StringName] = []
	StoryMarkView.open_list(
		_writer.desk, "Test", "", func(mark: StringName) -> void: added.append(mark)
	)
	await wait_process_frames(2)
	var picker := _writer._sheet as StoryPicker
	assert_true(picker._search.has_focus())
	assert_true(picker._new.disabled)
	_type(picker._search, "Nest moved")
	assert_eq(picker._new.text, "Add “Nest moved”")
	picker._search.text_submitted.emit("Nest moved")
	assert_eq(added, [&"nest_moved"] as Array[StringName])


func test_a_name_that_is_there_is_picked_and_not_added_again() -> void:
	var added: Array[StringName] = []
	StoryMarkView.open_list(
		_writer.desk, "Test", "", func(mark: StringName) -> void: added.append(mark)
	)
	await wait_process_frames(2)
	var picker := _writer._sheet as StoryPicker
	_type(picker._search, "bridge")
	assert_true(picker._new.disabled)
	picker._search.text_submitted.emit("bridge")
	assert_eq(added, [&"bridge"] as Array[StringName])


func test_undo_and_redo_say_what_they_did() -> void:
	var quest := _writer.desk.world().town.quests[0]
	_writer.desk.document.set_value(quest, &"is_draft", true, "Draft")
	_writer.desk.document.undo()
	assert_eq(_writer._told._words.text, "Undid “Draft” in %s." % quest.title)
	_writer.desk.document.redo()
	assert_eq(_writer._told._words.text, "Did “Draft” again in %s." % quest.title)


func test_the_writer_is_told_until_the_town_is_there() -> void:
	StoryTrial.write_plan(_writer.desk.world().town.quests[0])
	_writer._told.wait_for_town()
	for i in 30:
		_writer._told._look_for_town()
	assert_true(_writer._told.visible)
	assert_eq(_writer._told._words.text, StoryTold.STARTING)
	StoryTrial.note_started()
	_writer._told._look_for_town()
	assert_eq(_writer._told._words.text, StoryTold.STARTED)
	assert_false(_writer._told.is_waiting())


func _open_another() -> StoryWriter:
	var out := WRITER.instantiate() as StoryWriter
	out.folder = StoryCopy.FOLDER
	add_child_autofree(out)
	return out


func _type(line: LineEdit, words: String) -> void:
	line.text = words
	line.text_changed.emit(words)


func _is_in_view(page: StoryPage, field: Control) -> bool:
	return page._scroll.get_global_rect().grow(1.0).encloses(field.get_global_rect())


func _warning_of(thing: Resource, property: StringName) -> Label:
	for view: StoryFieldView in _writer.find_children("*", "StoryFieldView", true, false):
		if view.thing == thing and view.field.property == property:
			return view._warning
	return null
