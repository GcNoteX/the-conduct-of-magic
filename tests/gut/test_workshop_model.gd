extends GutTest

## The enchantment workshop's drafts, drawing, undo and saving

const FOLDER := "user://workshop_test/"
const TOWN := FOLDER + "town.tres"
const KIND := WorkshopItem.Kind

var library: WorkshopLibrary


func before_each() -> void:
	for folder: String in WorkshopLibrary.FOLDERS.values():
		DirAccess.make_dir_recursive_absolute(FOLDER + folder)
		for file in ResourceLoader.list_directory(WorkshopLibrary.CONTENT + folder):
			if file.ends_with(".tres"):
				DirAccess.copy_absolute(
					WorkshopLibrary.CONTENT + folder + "/" + file, FOLDER + folder + "/" + file
				)
	DirAccess.copy_absolute(WorkshopLibrary.TOWN_PATH, TOWN)
	library = WorkshopLibrary.new(FOLDER, TOWN)
	# The copied town names the real enchantments, so the copies get their worth by hand
	for item in library.of_kind(KIND.ENCHANTMENT):
		item.worth = 10
		item.saved_worth = 10
		library.town.shape_worth[item.saved as EnchantmentShape] = 10


func after_each() -> void:
	for folder: String in WorkshopLibrary.FOLDERS.values():
		for file in DirAccess.get_files_at(FOLDER + folder):
			DirAccess.remove_absolute(FOLDER + folder + "/" + file)
	DirAccess.remove_absolute(TOWN)


func _shape(id: StringName) -> WorkshopItem:
	return library.find_id(KIND.ENCHANTMENT, id)


func test_everything_is_read_and_nothing_starts_changed() -> void:
	assert_eq(library.of_kind(KIND.ENCHANTMENT).size(), 4)
	assert_eq(library.of_kind(KIND.REAGENT).size(), 4)
	assert_eq(library.of_kind(KIND.ESSENCE).size(), 3)
	assert_eq(library.changed_items().size(), 0)
	assert_eq(library.plain().id, &"plain")


func test_drawing_adds_nodes_and_erasing_takes_loose_ones_away() -> void:
	var shape := EnchantmentShape.new()
	var fire := library.node_types[1]
	ShapeEditing.add_thread(shape, Vector2i(0, 0), Vector2i(1, 0), library.plain())
	ShapeEditing.add_thread(shape, Vector2i(1, 0), Vector2i(1, 1), fire)
	ShapeEditing.add_thread(shape, Vector2i(1, 1), Vector2i(1, 0), fire)
	assert_eq(shape.links.size(), 2, "the same thread isn't drawn twice")
	assert_eq(shape.types, [library.plain(), library.plain(), fire] as Array[NodeType])
	ShapeEditing.add_thread(shape, Vector2i(0, 0), Vector2i(3, 0), fire)
	assert_eq(shape.links.size(), 2, "threads only join neighbours")
	ShapeEditing.remove_thread(shape, Vector2i(0, 0), Vector2i(1, 0))
	assert_eq(shape.cells, [Vector2i(1, 0), Vector2i(1, 1)] as Array[Vector2i])
	assert_eq(shape.links, [Vector2i(0, 1)] as Array[Vector2i])


func test_separate_pieces_are_noticed() -> void:
	var shape := EnchantmentShape.new()
	ShapeEditing.add_thread(shape, Vector2i(0, 0), Vector2i(1, 0), library.plain())
	assert_true(ShapeEditing.is_one_piece(shape))
	ShapeEditing.add_thread(shape, Vector2i(0, 2), Vector2i(1, 2), library.plain())
	assert_false(ShapeEditing.is_one_piece(shape))


func test_undo_and_redo_go_back_and_forth() -> void:
	var item := _shape(&"warding")
	library.history.edit(item, "Name", func(s: Resource) -> void: s.display_name = "Shielding")
	library.history.edit(item, "Colour", func(s: Resource) -> void: s.colour = Color.RED)
	assert_eq(library.changed_items(), [item] as Array[WorkshopItem])
	library.history.undo()
	assert_eq(item.draft.display_name, "Shielding")
	assert_ne(item.draft.colour, Color.RED)
	library.history.undo()
	assert_eq(item.draft.display_name, "Warding")
	assert_false(item.is_changed(), "undoing everything leaves nothing to save")
	assert_false(library.history.can_undo())
	library.history.redo()
	library.history.redo()
	assert_eq(item.draft.colour, Color.RED)
	assert_false(library.history.can_redo())


func test_typing_is_one_step_and_nothing_is_no_step() -> void:
	var item := _shape(&"warding")
	for text: String in ["S", "Sh", "Shield"]:
		library.history.edit(item, "Name", func(s: Resource) -> void: s.display_name = text, "name")
	library.history.edit(item, "Nothing", func(_s: Resource) -> void: pass)
	library.history.undo()
	assert_eq(item.draft.display_name, "Warding")


func test_saving_writes_only_what_changed() -> void:
	var item := _shape(&"mending")
	var before := FileAccess.get_file_as_string(item.path).split("\n")
	library.history.edit(item, "Words", func(s: Resource) -> void: s.summary = "Closes cuts")
	assert_eq(ContentSaver.new().save_all(library), "")
	var after := FileAccess.get_file_as_string(item.path).split("\n")
	assert_eq(after.size(), before.size())
	var different := 0
	for i in mini(before.size(), after.size()):
		if before[i] != after[i]:
			different += 1
	assert_eq(different, 1)
	assert_eq(library.changed_items().size(), 0)
	library.history.undo()
	assert_true(item.is_changed(), "undoing past a save is a change again")


func test_changing_one_stroke_of_a_style_keeps_the_rest_of_the_file() -> void:
	var item := _shape(&"mending")
	var before := FileAccess.get_file_as_string(item.path)
	library.history.edit(
		item, "Width", func(s: EnchantmentShape) -> void: s.link_art.widths[0] = 0.5
	)
	assert_eq(ContentSaver.new().save_all(library), "")
	var after := FileAccess.get_file_as_string(item.path)
	assert_eq(after.count("\n"), before.count("\n"))
	assert_eq(after.count("sub_resource"), before.count("sub_resource"))


func test_something_new_is_saved_and_reads_back() -> void:
	var draft: EnchantmentShape = _shape(&"warding").draft.duplicate(true)
	draft.display_name = "Frost’s Bite"
	draft.id = library.free_id(KIND.ENCHANTMENT, draft.display_name)
	ShapeEditing.set_type(draft, draft.cells[0], WorkshopLibrary.ANY_NODE)
	var item := library.add(KIND.ENCHANTMENT, draft)
	item.worth = 33
	assert_eq(draft.id, &"frosts_bite")
	assert_eq(ContentSaver.new().save_all(library), "")
	assert_eq(item.path, FOLDER + "enchantments/frosts_bite.tres")
	assert_false(item.is_changed())
	var read: EnchantmentShape = ResourceLoader.load(
		item.path, "", ResourceLoader.CACHE_MODE_IGNORE
	)
	assert_eq(read.links, draft.links)
	assert_eq(read.types[0].id, NodeType.ANY, "a node that can be anything stays that way")
	assert_eq(library.town.shape_worth[item.saved as EnchantmentShape], 33)
	assert_string_contains(FileAccess.get_file_as_string(TOWN), "frosts_bite.tres")
	assert_eq(library.free_id(KIND.ENCHANTMENT, "Frosts bite"), &"frosts_bite_2")


func test_deleting_waits_for_the_save_and_can_be_undone_after_it() -> void:
	var item := _shape(&"tempering")
	var path := item.path
	library.delete(item)
	assert_eq(library.shapes().size(), 3)
	assert_true(FileAccess.file_exists(path))
	assert_eq(ContentSaver.new().save_all(library), "")
	assert_false(FileAccess.file_exists(path))
	assert_eq(library.changed_items().size(), 0)
	library.history.undo()
	assert_eq(library.shapes().size(), 4)
	assert_eq(ContentSaver.new().save_all(library), "")
	assert_true(FileAccess.file_exists(path))


func test_a_new_file_never_replaces_another() -> void:
	var draft: EnchantmentShape = _shape(&"warding").draft.duplicate(true)
	draft.id = &"mending"
	library.add(KIND.ENCHANTMENT, draft)
	assert_string_contains(ContentSaver.new().save_all(library), "already a file")


func test_every_simple_style_dresses_an_enchantment() -> void:
	var looks := LookBook.simple(library.node_types)
	assert_gt(looks.size(), 5)
	for look in looks:
		var shape: EnchantmentShape = _shape(&"warding").draft.duplicate(true)
		look.dress(shape, [0, 1, 2, 3] as Array[EnchantmentLook.Part])
		for part in EnchantmentLook.Part.values():
			assert_true(look.is_worn_by(shape, part), look.display_name)
		assert_eq(shape.frame_art.size(), library.node_types.size())
		assert_eq(shape.link_art.strokes.size(), shape.link_art.widths.size())


func test_problems_are_told_in_words() -> void:
	var item := library.add(KIND.ENCHANTMENT, EnchantmentShape.new())
	assert_false(ContentProblems.can_be_saved(item, library))
	var texts := ContentProblems.of(item, library, null).map(
		func(p: WorkshopProblem) -> String: return p.text
	)
	assert_has(texts, "It needs a name.")
	assert_has(texts, "Nothing is drawn yet.")
	var iron := library.find_id(KIND.ESSENCE, &"iron")
	library.history.edit(iron, "More", func(e: Resource) -> void: e.max_reagents = 4)
	texts = ContentProblems.of(iron, library, null).map(
		func(p: WorkshopProblem) -> String: return p.text
	)
	assert_has(texts, "It takes up to 4 reagents, but its description says otherwise.")


func test_work_on_a_file_that_went_away_is_kept() -> void:
	var ruby := library.find_id(KIND.REAGENT, &"ruby")
	library.history.edit(ruby, "Name", func(r: Resource) -> void: r.display_name = "Garnet")
	DirAccess.remove_absolute(FOLDER + "reagents/ruby.tres")
	DirAccess.remove_absolute(FOLDER + "reagents/amber.tres")
	library.refresh()
	assert_has(library.changed_items(), ruby)
	assert_null(library.find_id(KIND.REAGENT, &"amber"), "nothing was being done to this one")


func test_changes_from_outside_are_read_in_full_and_not_undone() -> void:
	var ice := library.find_id(KIND.ESSENCE, &"ice")
	library.history.edit(ice, "Name", func(e: Resource) -> void: e.display_name = "Icy")
	assert_eq(ContentSaver.new().save_all(library), "")
	var file := FOLDER + "essences/ice.tres"
	var fresh: EssenceDefinition = ResourceLoader.load(file, "", ResourceLoader.CACHE_MODE_IGNORE)
	assert_ne(fresh.rules.size(), 0)
	fresh.rules = []
	fresh.summary = "Written elsewhere"
	ResourceSaver.save(fresh, file)
	library.refresh()
	var draft: EssenceDefinition = ice.draft
	assert_eq(draft.rules.size(), 0, "back to what it is when the file says nothing")
	assert_eq(draft.summary, "Written elsewhere")
	library.history.undo()
	assert_eq((ice.draft as EssenceDefinition).summary, "Written elsewhere")
