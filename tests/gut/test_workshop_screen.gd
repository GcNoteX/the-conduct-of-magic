extends GutTest

## The enchantment workshop's own screen: every page opens, drawing goes through undo, nothing is
## written without saving, and unsaved work comes back.

const SCENE := preload("res://tools/enchantment_workshop/enchantment_workshop.tscn")
const DRAFTS := "user://test_workshop_drafts.tres"


func before_each() -> void:
	_forget()


func after_each() -> void:
	_forget()


func _forget() -> void:
	if FileAccess.file_exists(DRAFTS):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(DRAFTS))


func _open(drafts: String = "") -> EnchantmentWorkshop:
	var out: EnchantmentWorkshop = SCENE.instantiate()
	out.drafts_file = drafts
	add_child_autofree(out)
	out.runner.finish_now()
	return out


func _page(workshop: EnchantmentWorkshop) -> EnchantmentPage:
	return workshop.find_children("*", "EnchantmentPage", true, false)[0]


func _board(workshop: EnchantmentWorkshop) -> ShapeBoard:
	return workshop.find_children("*", "ShapeBoard", true, false)[0]


func _mouse(board: ShapeBoard, cell: Vector2i, pressed: Variant = null) -> void:
	var event: InputEventMouse = InputEventMouseMotion.new()
	if pressed != null:
		event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed != false else 0
	event.position = board.place_of(cell)
	board._gui_input(event)


func test_every_page_opens_and_nothing_starts_changed() -> void:
	var workshop := _open()
	for page: EnchantmentWorkshop.Page in EnchantmentWorkshop.Page.values():
		workshop.show_page(page)
		await wait_process_frames(2)
	assert_false(workshop.has_changes(), "looking changes nothing")
	assert_not_null(workshop.runner.study, "the search ends")


func test_drawing_a_line_is_one_step_to_undo() -> void:
	var workshop := _open()
	await wait_process_frames(2)
	var page := _page(workshop)
	page._add_new()
	await wait_process_frames(2)
	var board := _board(workshop)
	_mouse(board, Vector2i(0, 0), true)
	_mouse(board, Vector2i(1, 0))
	_mouse(board, Vector2i(2, 0))
	_mouse(board, Vector2i(2, 0), false)
	assert_eq(page.item.draft.links.size(), 2, "two threads")
	workshop.library.history.undo()
	assert_eq(page.item.draft.links.size(), 0, "one undo takes the whole line")
	workshop.library.history.redo()
	assert_eq(page.item.draft.links.size(), 2)


func test_leaving_in_the_middle_of_a_line_keeps_undo_working() -> void:
	var workshop := _open()
	await wait_process_frames(2)
	var page := _page(workshop)
	page._add_new()
	await wait_process_frames(2)
	_mouse(_board(workshop), Vector2i(0, 0), true)
	_mouse(_board(workshop), Vector2i(1, 0))
	assert_true(workshop.library.history.is_mid_step())
	page.open_first()
	assert_false(workshop.library.history.is_mid_step())
	while workshop.library.history.can_undo():
		workshop.library.history.undo()
	assert_false(workshop.has_changes(), "everything can be undone")


func test_a_trial_gets_what_is_on_screen() -> void:
	var workshop := _open()
	var page: TryPage = workshop.find_children("*", "TryPage", true, false)[0]
	watch_signals(page)
	page.trial_asked.disconnect(workshop._try)
	page._ask()
	assert_signal_emitted(page, "trial_asked")
	var trial: WorkshopTrial = get_signal_parameters(page, "trial_asked")[0]
	assert_not_null(trial.essence, "it starts on something, even before the page was opened")
	assert_eq(trial.shapes.size(), workshop.library.shapes().size())
	assert_eq(trial.reagents.size(), workshop.library.reagents().size())


func test_unsaved_work_comes_back_as_a_step_to_undo() -> void:
	var first := WorkshopLibrary.new()
	var ruby := first.find_id(WorkshopItem.Kind.REAGENT, &"ruby")
	first.history.edit(ruby, "Name", func(r: ReagentDefinition) -> void: r.display_name = "Garnet")
	var draft := EnchantmentShape.new()
	draft.display_name = "Test rune"
	draft.id = first.free_id(WorkshopItem.Kind.ENCHANTMENT, draft.display_name)
	first.add(WorkshopItem.Kind.ENCHANTMENT, draft)
	KeptDrafts.keep(first, DRAFTS)
	var second := WorkshopLibrary.new()
	assert_eq(KeptDrafts.bring_back(second, DRAFTS), 2)
	assert_eq(second.find_id(WorkshopItem.Kind.REAGENT, &"ruby").draft.display_name, "Garnet")
	assert_not_null(second.find_id(WorkshopItem.Kind.ENCHANTMENT, draft.id))
	assert_eq(second.changed_items().size(), 2, "still not saved")
	second.history.undo()
	second.history.undo()
	assert_eq(second.changed_items().size(), 0)
	KeptDrafts.keep(second, DRAFTS)
	assert_false(FileAccess.file_exists(DRAFTS), "nothing unsaved, nothing kept")


## Turns ruby's fire into plain mana, which Flaming Blade can't be made without
func _spoil_ruby(workshop: EnchantmentWorkshop) -> void:
	var plain := workshop.library.plain()
	workshop.library.history.edit(
		workshop.library.find_id(WorkshopItem.Kind.REAGENT, &"ruby"),
		"Its node",
		func(r: ReagentDefinition) -> void: r.growth.element = plain
	)
	workshop.runner.finish_now()


func test_the_binding_follows_when_a_reagent_is_undone() -> void:
	var workshop := _open()
	await wait_process_frames(2)
	var page := _page(workshop)
	var blade := workshop.library.find_id(WorkshopItem.Kind.ENCHANTMENT, &"flaming_blade")
	page.open(blade)
	workshop.runner.finish_now()
	_spoil_ruby(workshop)
	var is_one_ruby := func(o: StudiedOrder) -> bool:
		return o.reagents.size() == 1 and o.reagents[0].id == &"ruby"
	var order: StudiedOrder = workshop.runner.study.orders.filter(is_one_ruby)[0]
	page.show_order(order)
	assert_string_contains(page._spot_label.text, "fire where plain mana grows")
	workshop._step(true)
	workshop.show_page(EnchantmentWorkshop.Page.ENCHANTMENTS)
	assert_string_starts_with(page._spot_label.text, "Place 1 of 3.")
	# The same order, clicked in a list made before the undo
	page.show_order(order)
	assert_string_starts_with(page._spot_label.text, "Place 1 of 3.")


func test_the_status_line_is_honest_about_what_breaks() -> void:
	var workshop := _open()
	await wait_process_frames(2)
	var ruby := workshop.library.find_id(WorkshopItem.Kind.REAGENT, &"ruby")
	var page: ReagentPage = workshop.find_children("*", "ReagentPage", true, false)[0]
	workshop.show_page(EnchantmentWorkshop.Page.REAGENTS)
	page.open(ruby)
	assert_eq(page._problems.heading(), "All good")
	_spoil_ruby(workshop)
	assert_eq(page._problems.heading(), "Saving would break something")
	workshop._step(true)
	assert_eq(page._problems.heading(), "Checking what changes…", "not what was true before")
	workshop.runner.finish_now()
	assert_eq(page._problems.heading(), "All good")
	workshop.library.history.edit(
		ruby, "Name", func(r: ReagentDefinition) -> void: r.display_name = "Garnet"
	)
	workshop.runner.finish_now()
	assert_eq(page._problems.heading(), "Ready to save")


func test_undo_and_redo_say_what_they_did() -> void:
	var workshop := _open()
	_spoil_ruby(workshop)
	workshop._step(true)
	assert_eq(workshop._status.text, "Undid “Its node” on Ruby")
	workshop._step(false)
	assert_eq(workshop._status.text, "Did again: “Its node” on Ruby")
	workshop._step(false)
	assert_eq(workshop._status.text, "Nothing left to redo")


func test_pairs_are_right_after_a_look_at_another_page() -> void:
	var workshop := _open()
	await wait_process_frames(2)
	var page := _page(workshop)
	workshop.show_page(EnchantmentWorkshop.Page.REAGENTS)
	workshop.runner.finish_now()
	assert_null(workshop.runner.study.focus)
	workshop.show_page(EnchantmentWorkshop.Page.ENCHANTMENTS)
	await wait_process_frames(2)
	workshop.runner.finish_now()
	var study := workshop.runner.study
	assert_eq(study.focus, study.find_shape(page.item.draft))
	var others := study.shapes.filter(func(s: EnchantmentShape) -> bool: return s != study.focus)
	var fits := func(s: EnchantmentShape) -> bool:
		return study.essences.any(
			func(e: EssenceDefinition) -> bool: return not study.together(s, e).is_empty()
		)
	assert_true(others.any(fits), "some of them fit on one item")


func test_the_search_still_knows_its_enchantment_after_reading_the_files_again() -> void:
	var workshop := _open()
	await wait_process_frames(2)
	workshop.read_files()
	workshop.runner.finish_now()
	assert_not_null(workshop.runner.study.focus)


func test_drafts_come_back_without_a_picture_that_is_gone() -> void:
	var first := WorkshopLibrary.new()
	for id: StringName in [&"ruby", &"amber"]:
		var item := first.find_id(WorkshopItem.Kind.REAGENT, id)
		first.history.edit(item, "Name", func(r: Resource) -> void: r.display_name = "New " + id)
	KeptDrafts.keep(first, DRAFTS)
	var text := FileAccess.get_file_as_string(DRAFTS)
	var find := RegEx.create_from_string('(?: uid="[^"]*")?( path="[^"]*)ruby.png')
	var file := FileAccess.open(DRAFTS, FileAccess.WRITE)
	file.store_string(find.sub(text, "$1gone.png"))
	file.close()
	assert_string_contains(FileAccess.get_file_as_string(DRAFTS), "gone.png")
	var second := WorkshopLibrary.new()
	assert_eq(KeptDrafts.bring_back(second, DRAFTS), 2)
	var ruby: ReagentDefinition = second.find_id(WorkshopItem.Kind.REAGENT, &"ruby").draft
	assert_eq(ruby.display_name, "New ruby")
	assert_null(ruby.icon)


func test_saving_after_stopping_the_search_still_says_what_changes() -> void:
	var workshop := _open()
	await wait_process_frames(2)
	var library := workshop.library
	var ruby := library.find_id(WorkshopItem.Kind.REAGENT, &"ruby")
	library.history.edit(
		ruby, "Element", func(r: ReagentDefinition) -> void: r.growth.element = library.plain()
	)
	workshop.runner.stop()
	workshop.ask_to_save()
	assert_true(workshop._sheet.visible)


func test_trying_an_essence_that_got_another_name_since() -> void:
	var workshop := _open()
	await wait_process_frames(2)
	var page: TryPage = workshop.find_children("*", "TryPage", true, false)[0]
	page._pick(null, &"something_gone")
	assert_not_null(workshop.library.find_id(WorkshopItem.Kind.ESSENCE, page._essence_id))
