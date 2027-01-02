extends GutTest

## What can go wrong around the story tool: git changing files behind it, drafts that come back at
## the wrong moment, files that can't be written, and lists that show something old

const WRITER := preload("res://tools/story_writer/story_writer.tscn")

var document: StoryDocument


func before_each() -> void:
	document = StoryCopy.open()


## Somebody else's new quest must not be thrown away because an old draft doesn't know it
func test_a_draft_does_not_delete_what_was_added_since() -> void:
	StoryMaker.new(document).add_patch(null, Vector2(500, 500), &"bridge", false)
	StoryUnsaved.keep(document)
	var other := _reopened()
	var maker := StoryMaker.new(other)
	var added := maker.add_quest("From elsewhere", Vector2(850, 900)).resource_path
	var place := StoryShopMaker.new(maker).add_place("Elsewhere", Vector2(850, 900)).id
	assert_true(other.save())

	var again := _reopened()
	assert_string_contains(StoryUnsaved.bring_back(again), "town.tres changed since")
	assert_eq(again.deleted_paths(), [] as Array[String])
	assert_has(again.world.paths(), added)
	assert_eq(again.world.town.patches.back().area.get_center(), Vector2(500, 500))
	assert_true(again.save())
	assert_true(FileAccess.file_exists(added))
	assert_true(_reopened().world.town.places.any(func(p: MapSpot) -> bool: return p.id == place))


## Otherwise it would come back much later, over newer words
func test_a_draft_that_changes_nothing_any_more_is_forgotten() -> void:
	document.set_value(document.world.town.quests[0], &"title", "Words", "Name")
	StoryUnsaved.keep(document)
	# Saved by another window, or pulled with git
	var other := _reopened()
	other.set_value(other.world.town.quests[0], &"title", "Words", "Name")
	assert_true(other.save())
	assert_eq(StoryUnsaved.bring_back(_reopened()), "")
	assert_false(FileAccess.file_exists(StoryUnsaved.path_for(StoryCopy.FOLDER)))


## “Keep mine, and save over them” means all of them, also the ones not changed here
func test_keeping_mine_writes_over_everything_changed_outside() -> void:
	var before := document.files.texts()
	var other := _reopened()
	other.set_value(other.world.town.quests[1], &"title", "From elsewhere", "Name")
	assert_true(other.save())
	document.set_value(document.world.town.quests[0], &"title", "Mine", "Name")
	document.keep_mine()
	assert_true(document.save())
	var path := document.world.town.quests[1].resource_path
	assert_eq(FileAccess.get_file_as_string(path), before[path])
	assert_eq(_reopened().world.town.quests[0].title, "Mine")
	assert_false(document.is_changed_outside())


func test_a_new_file_that_comes_out_broken_is_not_left_behind() -> void:
	var visitor := StoryMaker.new(document).add_visitor(document.world.people[0], [])
	assert_true(document.files.write(visitor))
	# What writing does once it notices. A file that is really broken makes the engine print a parse
	# error, and CI takes that for a test that didn't load.
	document.files._put_back(visitor.resource_path, "")
	assert_false(FileAccess.file_exists(visitor.resource_path))


func test_saving_something_new_twice_only_changes_what_is_different() -> void:
	var maker := StoryMaker.new(document)
	var quest := maker.copy_quest(document.world.town.quests[1])
	var place := StoryShopMaker.new(maker).copy_place(document.world.town.places[1])
	assert_true(document.save())
	var before := document.files.texts()
	document.set_value(quest, &"title", "Another", "Name")
	document.set_value(place, &"display_name", "Another", "Name")
	assert_true(document.save())
	var after := document.files.texts()
	var changed := 0
	for path in after:
		var old := before[path].split("\n")
		var new := after[path].split("\n")
		assert_eq(new.size(), old.size(), path)
		for i in mini(old.size(), new.size()):
			changed += int(old[i] != new[i])
	assert_eq(changed, 2)


func test_renaming_a_mark_keeps_the_map_as_it_was_shown() -> void:
	var writer: StoryWriter = await _open_writer()
	writer.show_tab(StoryWriter.Tab.MAP)
	var page := writer._pages[StoryWriter.Tab.MAP] as StoryMapPage
	page.board.finished.assign([&"bridge"])
	StoryMarks.rename(writer.desk.document, &"bridge", &"mended")
	await wait_process_frames(2)
	assert_eq(page.board.finished, [&"mended"] as Array[StringName])
	writer.desk.document.undo()
	await wait_process_frames(2)
	assert_eq(page.board.finished, [&"bridge"] as Array[StringName])


func test_the_list_next_to_the_map_follows_what_is_undone() -> void:
	var writer: StoryWriter = await _open_writer()
	writer.show_tab(StoryWriter.Tab.MAP)
	var page := writer._pages[StoryWriter.Tab.MAP] as StoryMapPage
	page.open(null)
	var patch := writer.desk.maker.add_patch(null, Vector2(500, 500), &"bridge", false)
	patch.display_name = "Test picture"
	page.open(null)
	writer.desk.document.undo()
	writer.desk.document.redo()
	await wait_process_frames(2)
	assert_true(_says(page, "Test picture"))
	writer.desk.document.undo()
	await wait_process_frames(2)
	assert_false(_says(page, "Test picture"))


## Words typed into a sheet are no part of the story yet, so Ctrl+Z there must leave it alone
func test_undo_in_a_sheet_leaves_the_story_alone() -> void:
	var writer: StoryWriter = await _open_writer()
	var quest := writer.desk.world().town.quests[0]
	writer.desk.document.set_value(quest, &"title", "Changed", "Name")
	(writer._pages[StoryWriter.Tab.QUESTS] as StoryQuestPage).ask_for_new()
	await wait_process_frames(2)
	var key := InputEventKey.new()
	key.keycode = KEY_Z
	key.ctrl_pressed = true
	key.pressed = true
	var line: LineEdit = writer._sheet.find_children("*", "LineEdit", true, false)[0]
	line.gui_input.emit(key)
	assert_eq(quest.title, "Changed")


func test_how_to_make_it_is_still_told_after_reading_again() -> void:
	var writer: StoryWriter = await _open_writer()
	writer.go_to(_somebody_with_a_wish(writer))
	await wait_process_frames(2)
	var before := _making(writer)
	assert_string_contains(before, "For example")
	writer._load_again()
	await wait_process_frames(2)
	assert_eq(_making(writer), before)


func test_how_to_make_it_follows_what_is_sold() -> void:
	var writer: StoryWriter = await _open_writer()
	var desk := writer.desk
	writer.go_to(_somebody_with_a_wish(writer))
	await wait_process_frames(2)
	assert_string_contains(_making(writer), "For example")
	desk.document.begin("Sell nothing")
	for place in desk.world().town.places:
		desk.document.set_value(place, &"stock", [] as Array[StockLine])
	desk.document.end()
	desk.check()
	assert_eq(_making(writer), "")


func test_nothing_stays_behind_when_the_tool_is_closed() -> void:
	var writer: StoryWriter = await _open_writer()
	for tab: StoryWriter.Tab in StoryWriter.TAB_NAMES:
		writer.show_tab(tab)
		await wait_process_frames(2)
	writer.play(writer.desk.world().town.quests[0])
	await wait_process_frames(2)
	var left: Array[WeakRef] = [
		weakref(writer.desk),
		weakref(writer.desk.document),
		weakref(writer.desk.world()),
		weakref(writer.desk.world().town),
	]
	writer.free()
	await wait_process_frames(2)
	for thing in left:
		assert_null(thing.get_ref())


func _open_writer() -> StoryWriter:
	var out := WRITER.instantiate() as StoryWriter
	out.folder = StoryCopy.FOLDER
	add_child_autofree(out)
	await wait_process_frames(2)
	return out


func _reopened() -> StoryDocument:
	var out := StoryDocument.new(StoryFiles.new(StoryCopy.FOLDER))
	out.load_all()
	return out


func _says(page: StoryPage, words: String) -> bool:
	return page.find_children("*", "Button", true, false).any(
		func(b: Button) -> bool: return words in b.text and not b.is_queued_for_deletion()
	)


func _somebody_with_a_wish(writer: StoryWriter) -> VisitorNeed:
	for visitor in writer.desk.world().visitors:
		if visitor.wanted != null and visitor.wanted.wish != null:
			return visitor
	return null


## What the open page says about how something can be made, or "" if it says nothing
func _making(writer: StoryWriter) -> String:
	for view: StoryWantedView in writer.find_children("*", "StoryWantedView", true, false):
		if view.is_visible_in_tree() and not view.is_queued_for_deletion():
			return view._making.text if view._making.visible else ""
	return ""
