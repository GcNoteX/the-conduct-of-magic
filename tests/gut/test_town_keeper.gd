extends GutTest

## Looking after the run being played: when it autosaves, closing the window, picking another
## run, and the prepared starts for testing

const TOWN := preload("res://town/content/town.tres")
const SCENE := preload("res://town/town.tscn")
const FOLDER := "user://test_town_keeper"
const HAND := TownSlot.Kind.HAND
const AUTO := TownSlot.Kind.AUTO

var slots: TownSlots


func before_each() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	slots = TownSlots.new(FOLDER, "")
	_clear()


func after_all() -> void:
	_clear()
	DirAccess.remove_absolute(FOLDER)


func test_a_new_run_is_written_once_something_happens() -> void:
	var screen := _open_screen()
	assert_true(screen._notice.visible)
	_close_window(screen)
	assert_eq(slots.all().size(), 0, "nothing to keep yet")
	screen.session.run.gold += 1
	_close_window(screen)
	assert_eq(slots.all().size(), 1)
	assert_eq(slots.all()[0].name, "Run 1")


func test_autosaves_wait_a_little_and_come_together() -> void:
	var screen := _open_screen()
	var keeper := screen._keeper
	watch_signals(keeper)
	screen.session.run.gold += 5
	for i in 3:
		screen._save()
		keeper._process(1.0)
	assert_signal_not_emitted(keeper, "autosaved")
	keeper._process(TownKeeper.SOONEST)
	keeper._process(TownKeeper.SOONEST)
	assert_signal_emit_count(keeper, "autosaved", 1)
	screen.session.run.gold += 5
	keeper._process(TownKeeper.LONGEST)
	assert_signal_emit_count(keeper, "autosaved", 2, "and now and then anyway")
	assert_gt(slots.all()[0].files[AUTO].seconds_played(), TownKeeper.LONGEST)


func test_closing_the_window_keeps_goods_on_a_stall_and_half_drawn_work() -> void:
	var screen := _open_screen()
	var run := screen.session.run
	run.bag.add(preload("res://town/content/goods/iron_dagger.tres"), 2)
	run.bag.add(preload("res://town/content/goods/ruby.tres"))
	var dagger := run.bag.contents[0]
	screen._on_enchant_wanted(dagger)
	screen._enchanting.board.insert(preload("res://enchanting/content/reagents/ruby.tres"))
	var design := screen._enchanting.board
	design.placed.append(design.placements(run.shapes[0], true)[0])
	screen._on_enchanted(design.to_design())
	screen._on_enchant_wanted(run.bag.contents[1])
	screen._close_enchanting()
	run.position = TOWN.stalls[0].position
	screen._on_picked_thing(TOWN.stalls[0])
	var stall := screen._stall.stall
	stall.wait()
	while stall.phase == StallSession.Phase.WAITING:
		stall.pass_time(5.0)
	assert_eq(stall.phase, StallSession.Phase.TALKING)
	_close_window(screen)
	var loaded := slots.all()[0].newest().to_run(TOWN)
	assert_eq(loaded.bag.contents.size(), run.bag.contents.size())
	assert_eq(loaded.bag.contents[0].describe(), dagger.describe())
	assert_eq(loaded.gold, run.gold)


func test_closing_the_window_when_saving_fails() -> void:
	var screen := _open_screen()
	var closed: Array[bool] = []
	screen._keeper.quit = func() -> void: closed.append(true)
	screen.session.run.gold += 5
	var was := screen._keeper.slot.folder
	screen._keeper.slot.folder = _blocked_folder()
	screen._keeper.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	assert_eq(closed, [] as Array[bool], "it asks first")
	assert_true(screen._keeper._closing.visible)
	screen._keeper._closing.hide()
	screen._keeper.slot.folder = was
	screen._keeper.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	assert_eq(closed, [true] as Array[bool])


func test_looking_at_an_older_save_replaces_nothing() -> void:
	var slot := _slot_with(10, HAND)
	_write(slot, 90, AUTO)
	slot = slots.find(slot.id)
	TownKeeper.open_next(slot, slot.files[HAND])
	var screen := _open_screen()
	assert_eq(screen.session.run.gold, 10)
	assert_false(screen._notice.visible, "it was picked from the list")
	_close_window(screen)
	assert_eq(slots.find(slot.id).files[AUTO].gold(), 90)
	screen.session.run.gold = 11
	_close_window(screen)
	slot = slots.find(slot.id)
	assert_eq(slot.files[AUTO].gold(), 11)
	assert_eq(slot.earlier()[0].gold(), 90, "the run that was further on can be gone back to")


func test_going_back_to_the_autosave_of_the_run_being_played() -> void:
	var slot := _slot_with(10, AUTO)
	var screen := _open_screen()
	screen.session.run.gold = 50
	TownKeeper.open_next(slots.find(slot.id), slots.find(slot.id).files[AUTO])
	assert_eq(screen._keeper.save(AUTO), OK, "leaving saves over that very file")
	screen.free()
	screen = _open_screen()
	assert_eq(screen.session.run.gold, 10)
	for gold in range(11, 20):
		screen.session.run.gold = gold
		screen._keeper.save(AUTO)
	var golds := slots.find(slot.id).earlier().map(func(f: TownSaveFile) -> int: return f.gold())
	assert_has(golds, 50, "and the run that was left is still there")


func test_the_newest_run_opens_by_itself_and_a_new_one_leaves_it() -> void:
	_slot_with(10, HAND)
	var slot := _slot_with(20, AUTO)
	var screen := _open_screen()
	assert_eq(screen.session.run.gold, 20)
	screen.session.run.gold = 25
	screen._start_again()
	screen.session.run.gold = 61
	_close_window(screen)
	assert_eq(slots.all().size(), 3)
	assert_eq(slots.find(slot.id).newest().gold(), 25, "what was done since is saved too")
	assert_eq(slots.all()[0].newest().gold(), 61)


func test_a_damaged_save_says_so() -> void:
	var slot := _slot_with(10, HAND)
	_write(slot, 20, HAND)
	var file := FileAccess.open(slot.path_of(HAND), FileAccess.WRITE)
	file.close()
	var screen := _open_screen()
	assert_eq(screen.session.run.gold, 10)
	assert_eq(screen._keeper.notes, PackedStringArray([TownKeeper.WAS_DAMAGED]))


func test_saving_by_hand_twice_keeps_the_older_save() -> void:
	_slot_with(10, HAND)
	var screen := _open_screen()
	screen.session.run.gold = 30
	for i in 5:
		screen._keeper.save(HAND)
	var slot := slots.all()[0]
	assert_eq(slot.files[HAND].gold(), 30)
	assert_eq(slot.earlier().size(), 1)
	assert_eq(slot.earlier()[0].gold(), 10)


func test_the_list_of_runs() -> void:
	var slot := _slot_with(10, HAND)
	_write(slot, 20, AUTO)
	_slot_with(30, HAND)
	var screen := _open_screen()
	var menu := RunsMenu.new(slots, screen._keeper)
	add_child_autofree(menu)
	assert_eq(_cards(menu).size(), 2)
	menu._on_copy_wanted(slots.find(slot.id))
	assert_eq(_cards(menu).size(), 3)
	menu._on_removal_wanted(slots.find(slot.id))
	assert_eq(_cards(menu).size(), 2)
	screen.session.run.gold = 99
	menu._on_save_wanted()
	assert_eq(slots.find(screen._keeper.slot.id).files[HAND].gold(), 99)


func test_prepared_starts() -> void:
	var files := ResourceLoader.list_directory(TestStartsBox.FOLDER)
	assert_gt(files.size(), 0)
	for file in files:
		if file.ends_with(".tres"):
			var start: TownStart = load(TestStartsBox.FOLDER.path_join(file))
			var run := start.to_run(TOWN)
			assert_eq(run.gold, start.gold, file)
			assert_eq(TownClock.day_of(run.minutes), start.day, file)
			assert_lte(run.bag.used_slots(), TownBag.SLOTS, file)
			assert_eq(TestStartsBox.prepare(run, slots), OK)
			var screen := _open_screen()
			assert_eq(screen.session.run.gold, start.gold)
			assert_eq(screen._keeper.slot.name, TestStartsBox.SLOT_NAME)
			screen.free()


func _open_screen() -> TownScreen:
	var screen: TownScreen = SCENE.instantiate()
	screen.slots = slots
	add_child_autofree(screen)
	screen._keeper.quit = func() -> void: pass
	return screen


func _close_window(screen: TownScreen) -> void:
	screen._keeper.notification(NOTIFICATION_WM_CLOSE_REQUEST)


func _slot_with(gold: int, kind: TownSlot.Kind) -> TownSlot:
	var slot := slots.make_new()
	_write(slot, gold, kind)
	return slots.find(slot.id)


func _write(slot: TownSlot, gold: int, kind: TownSlot.Kind) -> void:
	var run := TownSession.new(TOWN, null, 1).run
	run.gold = gold
	assert_eq(slot.write(TownSaveFile.for_run(run), kind), OK)


func _cards(menu: RunsMenu) -> Array:
	return menu._list.get_children().filter(func(c: Node) -> bool: return c is RunCard)


## A folder that can't be made, because a file has its name
func _blocked_folder() -> String:
	var path := FOLDER.path_join("blocked")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("x")
	file.close()
	return path


func _clear() -> void:
	for slot_id in DirAccess.get_directories_at(FOLDER):
		slots.remove(slots.find(slot_id))
	for file in DirAccess.get_files_at(FOLDER):
		DirAccess.remove_absolute(FOLDER.path_join(file))
