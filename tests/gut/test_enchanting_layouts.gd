extends GutTest

## The enchanting screen as a whole: designs, layouts, leaving, zooming, the guide, and what it
## remembers

const CONTENT := "res://enchanting/content/"

var _ruby: ReagentDefinition = load(CONTENT + "reagents/ruby.tres")
var _sapphire: ReagentDefinition = load(CONTENT + "reagents/sapphire.tres")
var _amber: ReagentDefinition = load(CONTENT + "reagents/amber.tres")
var _iron: EssenceDefinition = load(CONTENT + "essences/iron.tres")
var _flame: EnchantmentShape = load(CONTENT + "enchantments/flaming_blade.tres")
var _mend: EnchantmentShape = load(CONTENT + "enchantments/mending.tres")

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


# Designs


func test_a_design_can_be_drawn_again_and_undone() -> void:
	_hand.key(KEY_1)
	_draw(_flame)
	await wait_process_frames(2)
	var design := _screen.board.to_design()
	_open(_iron, [design])
	await wait_process_frames(2)
	assert_true(_screen.parts.recipes.visible)
	watch_signals(_screen)
	_screen.parts.recipes.draw_wanted.emit(design)
	assert_eq(_screen.board.placed[0].shape, _flame)
	assert_signal_not_emitted(_screen, "enchanted")
	_hand.key(KEY_Z, true)
	assert_true(_screen.board.reagents.is_empty(), "drawing it again is one step")
	_screen.parts.recipes.repeat_wanted.emit(design)
	assert_signal_emitted_with_parameters(_screen, "enchanted", [design])


func test_a_design_says_what_is_missing() -> void:
	var design := EnchantingDesign.new()
	design.essence = _iron
	design.reagents = [_ruby, _ruby]
	_open(_iron, [design])
	assert_eq(_screen.parts.recipes.missing_text(design), "1 more ruby")


# Layouts


func test_every_layout_keeps_what_was_done() -> void:
	_hand.key(KEY_1)
	_hand.key(KEY_2)
	_draw(_flame)
	await wait_process_frames(2)
	for i in EnchantingLayout.NAMES.size():
		_hand.key(KEY_F4)
		await wait_process_frames(4)
		assert_eq(EnchantingOptions.layout(), (i + 1) % EnchantingLayout.NAMES.size())
		for part in _screen.parts.all():
			assert_not_null(part.get_parent(), part.get_class())
		var inside := _screen.get_global_rect().grow(1.0)
		assert_true(inside.encloses(_screen.parts.actions.get_global_rect()))
		assert_true(inside.encloses(_screen.parts.view.get_global_rect()))
		_screen.board.clear_threads()
		_hand.drag([Vector2(-2, 0), Vector2(-1, 0)])
		assert_eq(_screen.board.placed.size(), 1)
	watch_signals(_screen)
	_screen.parts.enchant.pressed.emit()
	assert_signal_emitted(_screen, "enchanted")


func test_the_book_opens_at_the_picked_enchantment() -> void:
	_hand.key(KEY_2)
	_screen._pick(_mend)
	await wait_process_frames(2)
	EnchantingOptions.set_layout(2)
	await wait_process_frames(2)
	assert_true(_screen.parts.shelf._cards.has(_mend))
	_screen._pick(_flame)
	await wait_process_frames(2)
	assert_true(_screen.parts.shelf._cards.has(_flame))


func test_escape_stops_one_thing_at_a_time() -> void:
	_hand.key(KEY_1)
	await wait_process_frames(2)
	watch_signals(_screen)
	_screen._pick(_flame)
	_hand.click(_hand.node(Vector2i.ZERO))
	_hand.key(KEY_ESCAPE)
	assert_false(_screen._pen.is_waiting())
	assert_eq(_screen.picked, _flame)
	_hand.key(KEY_ESCAPE)
	assert_null(_screen.picked)
	assert_signal_not_emitted(_screen, "put_away")
	_hand.key(KEY_ESCAPE)
	assert_signal_emitted(_screen, "put_away")


func test_keys_do_nothing_while_hidden() -> void:
	_screen.hide()
	_hand.key(KEY_1)
	assert_true(_screen.board.reagents.is_empty())


func test_zoom_stays_within_reach_and_keeps_the_point() -> void:
	_hand.key(KEY_1)
	await wait_process_frames(2)
	var view := _screen.parts.view
	var at := _hand.node(Vector2i(1, 0))
	_hand.click(at, MOUSE_BUTTON_WHEEL_UP)
	assert_gt(view.zoom, 1.0)
	assert_almost_eq(_hand.node(Vector2i(1, 0)), at, Vector2(1, 1))
	_hand.drag_cells([Vector2i(0, 0), Vector2i(1, 0)])
	assert_eq(_screen.board.threads.size(), 1, "drawing works up close")
	for i in 20:
		_hand.click(at, MOUSE_BUTTON_WHEEL_DOWN)
	assert_eq(view.zoom, 1.0)
	assert_eq(view.pan, Vector2.ZERO)


# The guide


func test_the_guide_moves_on_as_the_player_does_it() -> void:
	EnchantingOptions.set_guide_seen(false)
	_open(_iron)
	await wait_process_frames(2)
	var guide := _screen._guide
	assert_true(guide.is_running())
	assert_eq(guide.step(), 0)
	_hand.key(KEY_3)
	await wait_process_frames(3)
	assert_eq(guide.step(), 0, "nothing fits on amber alone")
	assert_string_contains(guide._words.text, "Nothing fits")
	_hand.key(KEY_1, false, true)
	_hand.key(KEY_1)
	await wait_process_frames(3)
	assert_eq(guide.step(), 1)
	_screen._pick(_flame)
	await wait_process_frames(3)
	assert_eq(guide.step(), 2)
	var hint := _screen.parts.view.hint
	_hand.drag_cells(Binding.thread_ends(hint.threads()[0]))
	await wait_process_frames(3)
	assert_eq(guide.step(), 3)
	_hand.draw(hint)
	await wait_process_frames(3)
	assert_eq(guide.step(), 4)
	_screen.parts.enchant.pressed.emit()
	assert_false(guide.is_running())
	assert_true(EnchantingOptions.guide_seen())


func test_the_guide_goes_back_when_something_is_undone() -> void:
	EnchantingOptions.set_guide_seen(false)
	_open(_iron)
	_hand.key(KEY_1)
	await wait_process_frames(3)
	assert_eq(_screen._guide.step(), 1)
	_hand.key(KEY_Z, true)
	await wait_process_frames(3)
	assert_eq(_screen._guide.step(), 0)


func test_the_guide_can_be_skipped_and_played_again() -> void:
	EnchantingOptions.set_guide_seen(false)
	_open(_iron)
	_screen._guide.finish()
	assert_true(EnchantingOptions.guide_seen())
	_open(_iron)
	assert_false(_screen._guide.is_running())
	_hand.key(KEY_1)
	_draw(_flame)
	await wait_process_frames(3)
	_screen._replay_guide()
	for i in 4:
		await wait_process_frames(2)
		assert_eq(_screen._guide.step(), i, "steps already done wait for Next")
		_screen._guide._go_on()
	assert_eq(_screen._guide.step(), 4)


func test_preferences_survive_in_the_settings_file() -> void:
	EnchantingOptions.set_layout(2)
	EnchantingOptions.set_names_nodes(true)
	Settings.load_settings()
	assert_eq(EnchantingOptions.layout(), 2)
	assert_true(EnchantingOptions.names_nodes())


func test_text_size_reaches_the_screen() -> void:
	var before := Settings.get_text_scale()
	Settings.set_text_scale(1.0)
	var size := _screen.theme.default_font_size
	var button: Button = _screen.parts.tray._buttons[_ruby]
	var button_size := button.get_theme_font_size(&"font_size")
	Settings.set_text_scale(1.3)
	await wait_process_frames(2)
	assert_gt(_screen.theme.default_font_size, size)
	assert_gt(button.get_theme_font_size(&"font_size"), button_size)
	Settings.set_text_scale(before)
