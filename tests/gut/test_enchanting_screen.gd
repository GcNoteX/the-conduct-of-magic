extends GutTest

## The enchanting screen around the board: undo, reagents, hints and the reasons why
## something doesn’t fit

const CONTENT := "res://enchanting/content/"

var _ruby: ReagentDefinition = load(CONTENT + "reagents/ruby.tres")
var _sapphire: ReagentDefinition = load(CONTENT + "reagents/sapphire.tres")
var _amber: ReagentDefinition = load(CONTENT + "reagents/amber.tres")
var _iron: EssenceDefinition = load(CONTENT + "essences/iron.tres")
var _steel: EssenceDefinition = load(CONTENT + "essences/molten_steel.tres")
var _flame: EnchantmentShape = load(CONTENT + "enchantments/flaming_blade.tres")
var _mend: EnchantmentShape = load(CONTENT + "enchantments/mending.tres")
var _ward: EnchantmentShape = load(CONTENT + "enchantments/warding.tres")
var _temper: EnchantmentShape = load(CONTENT + "enchantments/tempering.tres")

var _real_path: String
var _screen: EnchantingScreen
var _hand: EnchantingHand


func before_each() -> void:
	_real_path = Settings.save_path
	Settings.save_path = "user://test_enchanting_settings.cfg"
	EnchantingOptions.set_guide_seen(true)
	EnchantingOptions.set_less_motion(true)
	EnchantingOptions.set_hints(EnchantingOptions.Hints.WHEN_PICKED)
	EnchantingOptions.set_layout(0)
	_screen = EnchantingScreen.new()
	add_child_autofree(_screen)
	_hand = EnchantingHand.new(_screen)
	_open(_iron)
	await wait_process_frames(3)


func after_each() -> void:
	DirAccess.remove_absolute(Settings.save_path)
	Settings.save_path = _real_path
	Settings.load_settings()


func _open(essence: EssenceDefinition, designs: Array[EnchantingDesign] = []) -> void:
	var board := EnchantingBoard.new(essence, [_flame, _mend])
	var stock: Dictionary[ReagentDefinition, int] = {_ruby: 1, _sapphire: 3, _amber: 2}
	_screen.open(essence.display_name, "", board, stock, designs)


func _draw(shape: EnchantmentShape) -> void:
	_hand.draw(_screen.finder.best_spot(shape))
	await wait_process_frames(2)


# Undo


func test_undo_and_redo_go_through_everything() -> void:
	var board := _screen.board
	_hand.key(KEY_1)
	_hand.key(KEY_2)
	assert_eq(board.reagents, [_ruby, _sapphire] as Array[ReagentDefinition])
	_hand.drag([Vector2(-2, 0), Vector2(1, 0)])
	assert_eq(board.threads.size(), 3)
	_hand.key(KEY_Z, true)
	assert_eq(board.threads.size(), 0, "a stroke is one step")
	_hand.key(KEY_Z, true)
	assert_eq(board.reagents, [_ruby] as Array[ReagentDefinition])
	_hand.key(KEY_Y, true)
	_hand.key(KEY_Z, true, true)
	assert_eq(board.reagents.size(), 2)
	assert_eq(board.threads.size(), 3)
	assert_false(_screen.history.can_redo())


func test_starting_over_can_be_undone() -> void:
	_hand.key(KEY_1)
	_hand.key(KEY_2)
	_draw(_flame)
	await wait_process_frames(2)
	assert_true(_screen.board.can_enchant())
	_hand.press_button(_screen.parts.tools._start_over)
	assert_true(_screen.board.reagents.is_empty())
	assert_false(_screen.board.can_enchant())
	_hand.key(KEY_Z, true)
	assert_eq(_screen.board.reagents.size(), 2)
	assert_eq(_screen.board.placed[0].shape, _flame)


func test_buttons_stay_where_they_are() -> void:
	# Clearing used to slide in where the triangles button was, under the mouse
	_open(_steel)
	_hand.key(KEY_1)
	await wait_process_frames(2)
	var tools := _screen.parts.tools
	var wells := tools._wells.global_position
	_hand.drag([Vector2(0, 0), Vector2(1, 0)])
	await wait_process_frames(2)
	assert_eq(tools._wells.global_position, wells)
	var ruby: Button = _screen.parts.tray._buttons[_ruby]
	_hand.drag([Vector2(0, 0), Vector2(-1, 0)])
	await wait_process_frames(2)
	assert_eq(_screen.parts.tray._buttons[_ruby], ruby, "not made again for every thread")


# Reagents


func test_number_keys_insert_and_take_out() -> void:
	_hand.key(KEY_3)
	assert_eq(_screen.board.reagents, [_amber] as Array[ReagentDefinition])
	_hand.key(KEY_1, false, true)
	assert_true(_screen.board.reagents.is_empty())
	_hand.key(KEY_9)
	assert_true(_screen.board.reagents.is_empty(), "no such reagent")


func test_says_why_a_reagent_does_not_go_in() -> void:
	_hand.key(KEY_1)
	_hand.key(KEY_1)
	assert_string_contains(_screen.parts.message.text, "no more ruby")
	_hand.key(KEY_2)
	_hand.key(KEY_2)
	assert_string_contains(_screen.parts.message.text, "only takes 2")
	assert_eq(_screen.board.reagents.size(), 2)


# Hints and reasons


func test_picking_shows_a_place_where_it_really_fits() -> void:
	_hand.key(KEY_1)
	_hand.key(KEY_2)
	await wait_process_frames(2)
	assert_null(_screen.parts.view.hint, "nothing is shown until it's asked for")
	_hand.click(_screen.parts.shelf.card_rect(_flame).get_center() - Vector2(0, 60))
	await wait_process_frames(2)
	assert_eq(_screen.picked, _flame)
	var hint := _screen.parts.view.hint
	assert_eq(hint.shape, _flame)
	_hand.draw(hint)
	await wait_process_frames(2)
	assert_eq(_screen.board.placed[0].threads(), hint.threads())
	assert_null(_screen.picked, "done, so it lets go")


func test_the_hint_leaves_room_for_the_other_enchantment() -> void:
	_hand.key(KEY_1)
	_hand.key(KEY_2)
	_draw(_flame)
	await wait_process_frames(2)
	assert_eq(_screen.finder.why_not(_mend), "")
	_draw(_mend)
	await wait_process_frames(2)
	assert_eq(_screen.board.placed.size(), 2)


func test_the_hint_follows_what_is_drawn_and_turns() -> void:
	_hand.key(KEY_1)
	_hand.key(KEY_2)
	_screen._pick(_mend)
	await wait_process_frames(2)
	var first := _screen.parts.view.hint
	_hand.key(KEY_R)
	await wait_process_frames(2)
	assert_ne(_screen.parts.view.hint.turn, first.turn)
	assert_eq(_screen.parts.shelf.turn_of(_mend), _screen.parts.view.hint.turn)


func test_hints_can_be_off_or_always_on() -> void:
	_hand.key(KEY_1)
	EnchantingOptions.set_hints(EnchantingOptions.Hints.ALWAYS)
	await wait_process_frames(2)
	assert_eq(_screen.parts.view.hint.shape, _flame, "the first that fits")
	EnchantingOptions.set_hints(EnchantingOptions.Hints.OFF)
	await wait_process_frames(2)
	assert_null(_screen.parts.view.hint)


func test_reasons_for_not_fitting() -> void:
	var board := _screen.board
	var finder := _screen.finder
	assert_eq(finder.why_not(_mend), "Insert a reagent first.")
	board.insert(_ruby)
	assert_eq(finder.why_not(_flame), "")
	assert_eq(finder.why_not(_mend), "Mending needs 2 water nodes, and this binding has none.")
	assert_not_null(finder.nearest_miss(_mend))
	assert_gt(finder.wrong_nodes(finder.nearest_miss(_mend)).size(), 0)
	board.known.append(_temper)
	assert_string_contains(finder.why_not(_temper), "needs 2 water nodes")


func test_progress_counts_the_threads_drawn() -> void:
	_hand.key(KEY_1)
	var spot := _screen.finder.best_spot(_flame)
	_hand.drag_cells(Binding.thread_ends(spot.threads()[0]))
	await wait_process_frames(2)
	assert_eq(_screen.states[_flame].short_text(), "1 of 4 threads")
	assert_string_contains(_screen.parts.message.text, "3 more threads")


# What the reagents could make at all


func _open_with(
	essence: EssenceDefinition, shape: EnchantmentShape, stock: Dictionary[ReagentDefinition, int]
) -> void:
	_screen.open("Item", "", EnchantingBoard.new(essence, [shape]), stock, [])
	while not _screen.search.is_done():
		_screen.search.work(100000)
	await wait_process_frames(2)


func test_says_when_no_reagent_the_player_has_can_make_it() -> void:
	await _open_with(_iron, _ward, {_ruby: 3, _sapphire: 3})
	assert_true(_screen.search.is_hopeless())
	assert_true(_screen.states[_ward].is_impossible)
	assert_eq(
		_screen.states[_ward].short_text(), "Needs other reagents", "before anything is tried"
	)
	assert_string_contains(_screen.parts.message.text, "None of your reagents")
	_hand.key(KEY_2)
	_screen._pick(_ward)
	await wait_process_frames(2)
	assert_string_contains(_screen.parts.message.text, "None of your reagents can make Warding")
	assert_string_contains(_screen.parts.message.text, "on iron")
	assert_null(_screen.parts.view.hint, "nothing is crossed, as if one more try would do it")


func test_says_when_other_reagents_or_another_order_would_do() -> void:
	# Of these, only amber and then sapphire holds it on iron
	await _open_with(_iron, _ward, {_ruby: 3, _sapphire: 3, _amber: 1})
	_hand.key(KEY_2)
	_screen._pick(_ward)
	await wait_process_frames(2)
	assert_false(_screen.states[_ward].is_impossible)
	assert_string_contains(_screen.parts.message.text, "another order, can do it")


func test_the_search_counts_how_many_the_player_has() -> void:
	# One sapphire alone holds no Mending, and two do
	await _open_with(_iron, _mend, {_sapphire: 1})
	assert_true(_screen.states[_mend].is_impossible)
	await _open_with(_iron, _mend, {_sapphire: 2})
	assert_false(_screen.states[_mend].is_impossible)


func test_the_search_agrees_with_the_solver() -> void:
	var stock: Dictionary[ReagentDefinition, int] = {_ruby: 2, _sapphire: 1, _amber: 1}
	var shapes: Array[EnchantmentShape] = [_flame, _mend, _ward, _temper]
	for essence: EssenceDefinition in [_iron, _steel, load(CONTENT + "essences/ice.tres")]:
		var search := MakeableSearch.new()
		search.start(essence, shapes, stock)
		while not search.is_done():
			search.work(100000)
		for shape in shapes:
			var wish := EnchantingWish.new()
			wish.wanted = [shape]
			var can := DesignSolver.solve(essence, wish, stock) != null
			var found := search.answer(shape) == MakeableSearch.Answer.YES
			assert_eq(found, can, "%s on %s" % [shape.id, essence.id])
		search.free()


func test_the_search_stops_when_its_time_is_up() -> void:
	var search := MakeableSearch.new()
	var stock: Dictionary[ReagentDefinition, int] = {_ruby: 3, _sapphire: 3, _amber: 3}
	search.start(_steel, [_flame, _mend, _ward, _temper], stock)
	search.work(0)
	assert_false(search.is_done(), "it takes turns with the rest of the game")
	search.free()


func test_traits_are_explained() -> void:
	assert_eq(_screen.parts.essence.tooltip_text, "")
	_open(_steel)
	_hand.key(KEY_1)
	await wait_process_frames(2)
	assert_string_contains(_screen.parts.tools._wells.tooltip_text, "7 or more fire triangles")
	assert_string_contains(_screen.parts.essence.tooltip_text, "Heated is")
	var view := _screen.parts.view
	var inside := view.from_threads(Vector2(0.5, 0.3))
	assert_eq(view.get_tooltip(inside), "")
	view.show_wells = true
	assert_string_contains(view.get_tooltip(inside), "Heated is")
