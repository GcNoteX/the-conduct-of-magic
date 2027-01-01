extends GutTest

## Saving the town prototype: everything in a run comes back, older versions are brought up to
## date, things that left the game are dropped without losing the rest, and runs in slots can be
## copied, renamed and deleted.

const TOWN := preload("res://town/content/town.tres")
const FLAME := preload("res://enchanting/content/enchantments/flaming_blade.tres")
const RUBY := preload("res://enchanting/content/reagents/ruby.tres")
const STEEL_DAGGER := preload("res://town/content/goods/steel_dagger.tres")
const FOLDER := "user://test_town_saves"
const OLD_SAVE := "user://test_town_saves_old/town_run.tres"
const FIXTURES := "res://tests/fixtures/town_saves/version_%s"
const HAND := TownSlot.Kind.HAND
const AUTO := TownSlot.Kind.AUTO

var slots: TownSlots


func before_each() -> void:
	_clear()
	slots = TownSlots.new(FOLDER, OLD_SAVE)


func after_all() -> void:
	_clear()


# Everything in a run


## Fails when a field is added to anything a save holds without `_full_run` filling it in, or
## without @export, which would leave it out of saves
func test_every_field_is_saved() -> void:
	var seen: Dictionary[StringName, Dictionary] = {}
	_look_through(_full_run(), seen)
	for kind in TownSaveCodec.KINDS:
		assert_true(seen.has(kind), "the full run has a %s" % kind)
		for field: String in seen.get(kind, {}):
			assert_true(seen[kind][field], "%s.%s is exported and filled in" % [kind, field])


func test_everything_comes_back() -> void:
	var run := _full_run()
	var slot := slots.make_new()
	assert_eq(slot.write(run, HAND), OK)
	var file := slots.find(slot.id).files[HAND]
	var loaded := file.to_run(TOWN)
	assert_eq(file.notes, PackedStringArray())
	assert_eq(_plain(loaded), _plain(run))
	assert_has(TOWN.stalls, loaded.requests[0].spot, "the game's own things aren't copied")
	assert_eq(loaded.bag.contents[0].design.traits[0], STEEL_DAGGER.essence.traits[0])


func test_half_drawn_work_comes_back() -> void:
	var session := TownSession.new(TOWN, null, 1)
	var dagger := _add_dagger(session.run)
	session.run.bag.add(_goods_of(RUBY), 2)
	var board := session.board_for(dagger)
	board.insert(RUBY)
	var threads := board.binding.all_threads()
	for i in 2:
		var ends := Binding.thread_ends(threads[i])
		board.draw_thread(ends[0], ends[1])
	session.note_drafts()
	var again := TownSession.new(TOWN, _reloaded(session.run))
	var back := again.board_for(again.run.bag.contents[0])
	assert_eq(back.reagents, board.reagents)
	assert_eq(back.threads.keys(), board.threads.keys())
	assert_eq(again.run.bag.reagents()[RUBY], 2, "nothing is used up before it's enchanted")


func test_learning_something_keeps_half_drawn_work() -> void:
	var session := TownSession.new(TOWN, null, 1)
	var dagger := _add_dagger(session.run)
	session.run.bag.add(_goods_of(RUBY))
	session.board_for(dagger).insert(RUBY)
	session.run.gold = 1000
	for place in TOWN.places:
		for lesson in place.lessons:
			session.learn(lesson)
	assert_eq(session.board_for(dagger).reagents, [RUBY] as Array[ReagentDefinition])
	assert_eq(session.board_for(dagger).known, session.run.shapes)


# Older versions


func test_a_version_1_save_is_brought_up_to_date() -> void:
	var file := TownSaveFile.open(FIXTURES % "1.tres")
	assert_eq(file.version, 1)
	var run := file.to_run(TOWN)
	assert_eq([run.gold, file.day(), run.earned, run.spent, run.luck], [178, 4, 538, 420, 7])
	assert_almost_eq(run.energy, 49.86, 0.01)
	assert_eq(run.shapes.size(), 4)
	assert_eq(run.designs.size(), 5)
	_check_bag(run)
	assert_eq(run.requests.size(), 0, "timed requests are gone")
	assert_eq(file.notes, PackedStringArray([TownSaveSteps.GONE_REQUESTS]))
	var session := TownSession.new(TOWN, run)
	var bridge := TOWN.quests[0]
	assert_eq(bridge.id, TownSaveSteps.BRIDGE)
	assert_true(session.quests.is_done(bridge), "the bridge they mended stays mended")
	assert_false(session.quests.has_met(TOWN.quests[1]))
	assert_true(TownBot.new(session).play(14), "the run can still be won")


func test_a_version_2_save_is_brought_up_to_date() -> void:
	var file := TownSaveFile.open(FIXTURES % "2.tres")
	assert_eq(file.version, 2)
	var run := file.to_run(TOWN)
	assert_eq([run.gold, file.day(), run.earned, run.sold], [99, 3, 1951, 21])
	assert_eq(file.notes, PackedStringArray())
	_check_bag(run)
	assert_eq(run.requests.size(), 4)
	assert_eq(run.last_needed[&"ada_rain"], 3)
	assert_gt(run.house_bought_at, 0.0)
	var session := TownSession.new(TOWN, run)
	for quest in TOWN.quests:
		assert_true(session.quests.is_done(quest), quest.title)


func test_a_version_3_save_still_opens() -> void:
	var file := TownSaveFile.open(FIXTURES % "3.json")
	assert_eq(file.version, 3)
	var run := file.to_run(TOWN)
	assert_eq(file.notes, PackedStringArray())
	assert_eq(run.requests.size(), 1)
	assert_not_null(run.bag.contents[0].draft)


func test_a_newer_save_is_left_alone() -> void:
	var slot := _saved_slot(50)
	var path := slot.path_of(HAND)
	var newer := FileAccess.get_file_as_string(path).replace('"i:3"', '"i:99"')
	_write(path, newer)
	var file := slots.find(slot.id).files[HAND]
	assert_eq(file.version, 99)
	assert_null(file.to_run(TOWN))
	assert_eq(file.notes, PackedStringArray([TownSaveFile.TOO_NEW]))
	assert_eq(FileAccess.get_file_as_string(path), newer)


func test_the_save_from_before_slots_moves_into_one() -> void:
	DirAccess.make_dir_recursive_absolute(OLD_SAVE.get_base_dir())
	DirAccess.copy_absolute(FIXTURES % "2.tres", OLD_SAVE)
	var found := TownSlots.new(FOLDER, OLD_SAVE).all()
	assert_eq(found.size(), 1)
	assert_eq(found[0].name, TownSlots.FIRST_NAME)
	assert_eq(found[0].files[HAND].to_run(TOWN).gold, 99)
	assert_false(FileAccess.file_exists(OLD_SAVE))
	assert_true(
		FileAccess.file_exists(found[0].folder.path_join("town_run.tres")), "the old file is kept"
	)
	assert_eq(TownSlots.new(FOLDER, OLD_SAVE).all().size(), 1, "it's only moved once")


func test_a_damaged_old_save_is_not_touched() -> void:
	DirAccess.make_dir_recursive_absolute(OLD_SAVE.get_base_dir())
	var text := FileAccess.get_file_as_string(FIXTURES % "2.tres")
	_write(OLD_SAVE, text.left(text.length() - 300))
	var again := TownSlots.new(FOLDER, OLD_SAVE)
	assert_eq(again.all().size(), 0)
	assert_eq(again.count_broken(), 1)
	assert_true(FileAccess.file_exists(OLD_SAVE))


# Things that left the game


func test_missing_things_are_dropped_and_the_rest_is_kept() -> void:
	var run := _full_run()
	run.bag.add(_goods_of(RUBY), 2)
	var goods := "res://town/content/goods/%s.tres"
	var file := _edited(run, goods % "ruby", goods % "moon_cheese", &"ruby", &"moon_cheese")
	var loaded := file.to_run(TOWN)
	assert_eq(loaded.gold, run.gold)
	assert_eq(loaded.bag.contents.size(), run.bag.contents.size() - 1)
	assert_eq(file.notes, PackedStringArray([TownSaveFile.MISSING_NOTE % "moon cheese"]))


func test_an_enchantment_that_is_gone_leaves_a_plain_item() -> void:
	var at := "res://enchanting/content/enchantments/%s.tres"
	var file := _edited(
		_full_run(), at % "flaming_blade", at % "gone", &"flaming_blade", &"gone"
	)
	var loaded := file.to_run(TOWN)
	assert_eq(loaded.bag.contents[0].goods, STEEL_DAGGER)
	assert_null(loaded.bag.contents[0].design)
	assert_eq(loaded.designs.size(), 0)


func test_a_renamed_file_is_found_by_its_id() -> void:
	var run := _full_run()
	var goods := "res://town/content/goods/%s.tres"
	var file := _edited(run, goods % "steel_dagger", goods % "old_name", &"", &"")
	var loaded := file.to_run(TOWN)
	assert_eq(loaded.bag.contents[0].goods, STEEL_DAGGER)
	assert_eq(file.notes, PackedStringArray())


func test_edited_quests_and_shops_still_work() -> void:
	var run := _full_run()
	run.quest_answers[&"deleted_quest"] = PackedInt32Array([0])
	run.quest_answers[TOWN.quests[0].id] = PackedInt32Array([7, 0, 0, 0, 0, 0, 0])
	run.stock[&"market"] = PackedInt32Array([1])
	run.stock.erase(&"camp")
	run.position = Vector2(-500, 90000)
	var file := TownSaveFile.for_run(run)
	var loaded := file.to_run(TOWN)
	assert_eq(file.notes.size(), 1)
	assert_false(loaded.quest_answers.has(&"deleted_quest"))
	var session := TownSession.new(TOWN, loaded)
	for quest in TOWN.quests:
		session.quests.choices_made(quest)
	for place in TOWN.places:
		for i in place.stock.size():
			assert_gte(session.stock_left(place, i), 0)
	assert_eq(loaded.position, TOWN.start)


func test_wrong_kinds_of_data_are_ignored() -> void:
	var file := TownSaveFile.for_run(_full_run())
	for field: String in file._run.keys():
		if field != "kind":
			for wrong: Variant in [null, "text", -3, [null, 4, {"kind": "Node"}], {1: 2}]:
				var was: Variant = file._run[field]
				file._run[field] = wrong
				assert_not_null(file.to_run(TOWN), field)
				file._run[field] = was


func test_a_save_cannot_bring_its_own_things() -> void:
	var codec := TownSaveCodec.new()
	for bad: Dictionary in [
		{"kind": "TownScreen"},
		{"at": "user://evil.tres"},
		{"at": "res://../evil.tres"},
		{"at": "res://town/screen/town_screen.gd"},
		{"at": "res://town/content/town.tres"},
	]:
		assert_null(codec._decode(bad, &"GoodsDefinition"))
	var evil := FileAccess.get_file_as_string(FIXTURES % "2.tres")
	assert_eq(OldTownSave.read(evil + '\n[sub_resource type="GDScript" id="x"]\n'), {})


# Slots


func test_hand_saves_and_autosaves_are_apart() -> void:
	var slot := _saved_slot(50)
	var run := _full_run()
	run.gold = 60
	slot.write(run, AUTO)
	slot = slots.find(slot.id)
	assert_eq(slot.files[HAND].gold(), 50)
	assert_eq(slot.files[AUTO].gold(), 60)
	assert_eq(slot.newest().gold(), 60)


func test_earlier_saves_can_still_be_opened() -> void:
	var slot := _saved_slot(1)
	for gold in range(2, 7):
		_save(slot, gold, AUTO)
	_save(slot, 7, HAND)
	slot = slots.find(slot.id)
	var golds := slot.earlier().map(func(f: TownSaveFile) -> int: return f.gold())
	assert_eq(golds, [5, 4, 3, 2, 1])


func test_a_damaged_save_falls_back_to_the_one_before() -> void:
	var slot := _saved_slot(1)
	_save(slot, 2, HAND)
	var path := slot.path_of(HAND)
	var whole := FileAccess.get_file_as_string(path)
	for broken: String in ["", "{", "\u0000\u0000\u0000", whole.left(whole.length() / 2)]:
		_write(path, broken)
		slot = slots.find(slot.id)
		assert_eq(slot.files[HAND].gold(), 1)
		assert_true(slot.is_recovered)
	_save(slot, 3, HAND)
	slot = slots.find(slot.id)
	assert_eq(slot.files[HAND].gold(), 3)
	assert_false(slot.is_recovered)
	assert_eq(slot.earlier()[0].gold(), 1, "the damaged file didn't push out the good one")


func test_copy_rename_and_delete() -> void:
	var slot := _saved_slot(50)
	slot.rename("  Bram’s apprentice  ")
	assert_eq(slots.find(slot.id).name, "Bram’s apprentice")
	var copy := slots.copy(slots.find(slot.id))
	assert_eq(copy.name, "Bram’s apprentice, copy")
	_save(copy, 70, HAND)
	assert_eq(slots.find(slot.id).files[HAND].gold(), 50, "the two go their own ways")
	assert_eq(slots.all().size(), 2)
	slots.remove(copy)
	assert_eq(slots.all().size(), 1)
	assert_false(DirAccess.dir_exists_absolute(copy.folder))
	slot.rename("   ")
	assert_eq(slots.find(slot.id).name, "Run 1", "a run always has some name")
	slot.rename("x".repeat(200))
	assert_eq(slots.find(slot.id).name.length(), TownSlot.LONGEST_NAME)


func test_a_new_run_never_takes_a_used_place() -> void:
	var first := _saved_slot(1)
	var second := _saved_slot(2)
	slots.remove(first)
	assert_eq(slots.make_new().id, first.id)
	assert_ne(slots.make_new().id, second.id)


func _full_run() -> TownRun:
	var run := TownRun.new()
	run.minutes = 2000.5
	run.gold = 321
	run.energy = 55.25
	run.position = TOWN.start + Vector2(1.5, 0)
	run.shapes = TOWN.start_shapes.duplicate()
	run.finished = [&"bridge"]
	run.quest_answers = {TOWN.quests[0].id: PackedInt32Array([0])}
	run.last_seen = {&"ada": 612.5}
	run.last_needed = {&"ada_rain": 1}
	for place in TOWN.places:
		var counts: PackedInt32Array = []
		for line in place.stock:
			counts.append(line.each_morning - 1)
		run.stock[place.id] = counts
	run.sold = 3
	run.earned = 400
	run.spent = 200
	run.house_bought_at = 1999.0
	run.luck = 77
	run.seconds_played = 12.5
	var request := StallRequest.new()
	request.spot = TOWN.stalls[0]
	request.need = request.spot.visitors[0]
	request.asked_at = 700.0
	run.requests = [request]
	var board := EnchantingBoard.new(STEEL_DAGGER.essence, run.shapes)
	board.insert(RUBY)
	board.placed.append(board.placements(FLAME, true)[2])
	var design := board.to_design()
	design.traits = STEEL_DAGGER.essence.traits.duplicate()
	var ends := Binding.thread_ends(_free_thread(board))
	board.draw_thread(ends[0], ends[1])
	var dagger := _add_dagger(run)
	dagger.count = 2
	dagger.design = design
	dagger.draft = EnchantingDraft.of(board)
	run.designs = [design]
	return run


func _free_thread(board: EnchantingBoard) -> Vector4i:
	for thread in board.binding.all_threads():
		if not board.claimed().has(thread):
			return thread
	return Vector4i.ZERO


func _add_dagger(run: TownRun) -> CarriedGoods:
	run.bag.add(STEEL_DAGGER)
	return run.bag.contents[-1]


func _goods_of(reagent: ReagentDefinition) -> GoodsDefinition:
	for place in TOWN.places:
		for line in place.stock:
			if line.goods.reagent == reagent:
				return line.goods
	return null


## Marks which fields of each kind of thing are exported and were given an unusual value
func _look_through(thing: Resource, seen: Dictionary[StringName, Dictionary]) -> void:
	var kind := (thing.get_script() as Script).get_global_name()
	var usual: Resource = TownSaveCodec.KINDS[kind].new()
	var fields: Dictionary = seen.get_or_add(kind, {})
	for field in thing.get_property_list():
		if field.usage & PROPERTY_USAGE_SCRIPT_VARIABLE == 0:
			continue
		var value: Variant = thing.get(field.name)
		var is_exported: bool = field.usage & PROPERTY_USAGE_STORAGE != 0
		var is_filled: bool = is_exported and not _is_same(value, usual.get(field.name))
		fields[field.name] = fields.get(field.name, false) or is_filled
		for held: Variant in value if value is Array else [value]:
			if held is Resource and held.resource_path.is_empty():
				_look_through(held, seen)


func _is_same(a: Variant, b: Variant) -> bool:
	return typeof(a) == typeof(b) and a == b


## A run as plain data, to compare two of them
func _plain(run: TownRun) -> Dictionary:
	return TownSaveCodec.new().encode(run)


func _reloaded(run: TownRun) -> TownRun:
	var slot := slots.make_new()
	slot.write(run, HAND)
	return slots.find(slot.id).files[HAND].to_run(TOWN)


## A save where a file the game has goes by another name, as if it was there once
func _edited(
	run: TownRun, path: String, new_path: String, id: StringName, new_id: StringName
) -> TownSaveFile:
	var slot := slots.make_new()
	slot.write(run, HAND)
	var text := FileAccess.get_file_as_string(slot.path_of(HAND))
	assert_true(text.contains(path))
	text = text.replace(path, new_path)
	if id != &"":
		text = text.replace('"sn:%s"' % id, '"sn:%s"' % new_id)
	_write(slot.path_of(HAND), text)
	return slots.find(slot.id).files[HAND]


func _check_bag(run: TownRun) -> void:
	var texts := run.bag.contents.map(func(c: CarriedGoods) -> String: return c.describe())
	var wanted := ["Steel dagger with Flaming Blade, Heated", "Ruby", "Iron shield", "Timber"]
	assert_eq(texts, wanted)
	assert_eq(run.bag.count_of(_goods_of(RUBY)), 3)


func _saved_slot(gold: int) -> TownSlot:
	var slot := slots.make_new()
	_save(slot, gold, HAND)
	return slots.find(slot.id)


func _save(slot: TownSlot, gold: int, kind: TownSlot.Kind) -> void:
	var run := _full_run()
	run.gold = gold
	assert_eq(slot.write(run, kind), OK)


func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _clear() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	DirAccess.make_dir_recursive_absolute(OLD_SAVE.get_base_dir())
	for id in DirAccess.get_directories_at(FOLDER):
		_clear_folder(FOLDER.path_join(id))
	_clear_folder(OLD_SAVE.get_base_dir())
	DirAccess.remove_absolute(FOLDER)


func _clear_folder(folder: String) -> void:
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)
