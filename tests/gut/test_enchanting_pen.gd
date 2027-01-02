extends GutTest

## Drawing on the enchanting screen with a real mouse: fast strokes, missed nodes, clicking from
## node to node, and taking things away

const CONTENT := "res://enchanting/content/"

var _ruby: ReagentDefinition = load(CONTENT + "reagents/ruby.tres")
var _sapphire: ReagentDefinition = load(CONTENT + "reagents/sapphire.tres")
var _iron: EssenceDefinition = load(CONTENT + "essences/iron.tres")
var _flame: EnchantmentShape = load(CONTENT + "enchantments/flaming_blade.tres")
var _mend: EnchantmentShape = load(CONTENT + "enchantments/mending.tres")
var _ward: EnchantmentShape = load(CONTENT + "enchantments/warding.tres")

var _real_path: String
var _screen: EnchantingScreen
var _board: EnchantingBoard
var _hand: EnchantingHand


func before_each() -> void:
	_real_path = Settings.save_path
	Settings.save_path = "user://test_enchanting_settings.cfg"
	EnchantingOptions.set_guide_seen(true)
	EnchantingOptions.set_less_motion(true)
	_screen = EnchantingScreen.new()
	add_child_autofree(_screen)
	_open([_flame, _mend])
	_hand = EnchantingHand.new(_screen)
	await wait_process_frames(3)


func after_each() -> void:
	DirAccess.remove_absolute(Settings.save_path)
	Settings.save_path = _real_path
	Settings.load_settings()


func _open(known: Array[EnchantmentShape]) -> void:
	_board = EnchantingBoard.new(_iron, known)
	_board.insert(_ruby)
	_board.insert(_sapphire)
	var stock: Dictionary[ReagentDefinition, int] = {_ruby: 3, _sapphire: 3}
	_screen.open("Iron", "", _board, stock, [])


func test_a_fast_stroke_draws_every_thread_it_passes() -> void:
	_hand.drag([Vector2(-2, 0), Vector2(2, 0)])
	assert_eq(_board.threads.size(), 4)


func test_a_node_missed_by_a_little_is_still_drawn_to() -> void:
	# Past the second node by nearly half a thread, which used to leave the pen stuck behind
	_hand.drag([Vector2(-2, 0), Vector2(-1, 0.45), Vector2(0, 0), Vector2(1, 0), Vector2(2, 0)])
	assert_eq(_board.threads.size(), 4)
	assert_true(_board.threads.has(Binding.thread(Vector2i(-2, 0), Vector2i(-1, 0))))


func test_going_back_undoes_and_closing_a_triangle_does_not() -> void:
	_hand.drag([Vector2(0, 0), Vector2(1, 0), Vector2(2, 0), Vector2(1, 0), Vector2(0, 0)])
	assert_eq(_board.threads.size(), 0)
	_hand.drag_cells([Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, 0)])
	assert_eq(_board.threads.size(), 3)


func test_the_pen_carries_on_across_a_gap() -> void:
	_board.take_out(0)
	await wait_process_frames(2)
	assert_false(_board.binding.nodes.has(Vector2i.ZERO), "a lone sapphire leaves a hole")
	_board.insert(_sapphire)
	await wait_process_frames(2)
	_hand.drag([Vector2(-2, 0), Vector2(2, 0)])
	assert_eq(_board.threads.size(), 2)


func test_a_stroke_may_start_beside_a_node() -> void:
	_hand.drag([Vector2(0.5, 0.05), Vector2(1, 0), Vector2(2, 0)])
	assert_eq(_board.threads.size(), 1)


func test_clicking_from_node_to_node_draws() -> void:
	_hand.click(_hand.node(Vector2i(-2, 0)))
	assert_true(_screen._pen.is_waiting())
	_hand.click(_hand.node(Vector2i(-1, 0)))
	_hand.click(_hand.node(Vector2i(1, 0)))
	assert_eq(_board.threads.size(), 3, "a click further along the row draws all the way")
	_hand.click(_hand.node(Vector2i(1, 0)))
	assert_false(_screen._pen.is_waiting(), "clicking the same node again stops")
	_hand.click(_hand.node(Vector2i(2, 0)))
	assert_eq(_board.threads.size(), 3)


func test_a_near_miss_while_clicking_takes_nothing_away() -> void:
	_hand.drag([Vector2(-2, 0), Vector2(0, 0)])
	_hand.click(_hand.node(Vector2i(1, 0)))
	_hand.click(_hand.place(Vector2(-0.5, 0)))
	assert_eq(_board.threads.size(), 2)
	assert_false(_screen._pen.is_waiting())


func test_an_enchantment_lights_up_when_clicked_together() -> void:
	var p := _screen.finder.best_spot(_mend)
	var ends := p.threads().map(func(t: Vector4i) -> Array[Vector2i]: return Binding.thread_ends(t))
	for pair: Array[Vector2i] in ends:
		_hand.click(_hand.node(pair[0]))
		_hand.click(_hand.node(pair[1]))
		_hand.click(_hand.node(pair[1]))
	assert_true(_screen.finder.is_on_board(_mend))


func test_a_thread_goes_on_a_click_but_not_on_a_drag() -> void:
	_hand.drag([Vector2(0, 0), Vector2(1, 0)])
	_hand.move(_hand.place(Vector2(0.5, 0)))
	_hand.press()
	_hand.move(_hand.place(Vector2(0.5, 0.5)))
	_hand.release()
	assert_eq(_board.threads.size(), 1, "the player changed their mind")
	_hand.click(_hand.place(Vector2(0.5, 0)))
	assert_eq(_board.threads.size(), 0)


func test_the_pen_comes_up_when_the_button_was_let_go_elsewhere() -> void:
	_hand.move(_hand.node(Vector2i(0, 0)))
	_hand.press()
	_hand.move(_hand.node(Vector2i(1, 0)))
	assert_true(_screen._pen.is_drawing())
	_hand._held = 0
	_hand.move(_hand.node(Vector2i(2, 0)))
	assert_false(_screen._pen.is_drawing())
	assert_eq(_board.threads.size(), 1)
	assert_false(_screen.history.holding)


func test_opening_another_item_mid_stroke_leaves_nothing_behind() -> void:
	_hand.move(_hand.node(Vector2i(0, 0)))
	_hand.press()
	_hand.move(_hand.node(Vector2i(1, 0)))
	_open([_ward])
	_hand.move(_hand.node(Vector2i(2, 0)))
	_hand.release()
	assert_eq(_board.threads.size(), 0)


func test_taking_a_reagent_out_mid_stroke_is_safe() -> void:
	_hand.move(_hand.node(Vector2i(1, 0)))
	_hand.press()
	_hand.move(_hand.node(Vector2i(2, 0)))
	_hand.key(KEY_2, false, true)
	_hand.move(_hand.place(Vector2(3, 0)))
	_hand.move(_hand.node(Vector2i(0, 0)))
	_hand.release()
	assert_eq(_board.reagents.size(), 1)
	for t in _board.threads:
		for cell in Binding.thread_ends(t):
			assert_true(_board.binding.nodes.has(cell))


func test_hovering_does_not_flicker_at_the_edge_of_a_node() -> void:
	_hand.move(_hand.node(Vector2i(0, 0)))
	var view := _screen.parts.view
	assert_eq(view.hover.kind, BoardSpot.Kind.NODE)
	for x: float in [0.35, 0.39, 0.35, 0.39]:
		_hand.move(_hand.place(Vector2(0, x)))
		assert_eq(view.hover.kind, BoardSpot.Kind.NODE)
	_hand.move(_hand.place(Vector2(0, 0.47)))
	assert_ne(view.hover.kind, BoardSpot.Kind.NODE)


func test_moving_the_mouse_draws_no_enchantment_again() -> void:
	_hand.draw(_screen.finder.best_spot(_flame))
	await wait_process_frames(3)
	var layer: EnchantmentLayer = _screen.parts.view._layers.values()[0]
	watch_signals(layer)
	for i in 10:
		_hand.move(_hand.place(Vector2(i * 0.2 - 1.0, 0.3)))
		await wait_process_frames(1)
	assert_signal_not_emitted(layer, "draw")


func test_a_stroke_may_start_at_the_node_the_pen_waits_on() -> void:
	_hand.click(_hand.node(Vector2i(-2, 0)))
	_hand.drag([Vector2(-2, 0), Vector2(0, 0)])
	assert_eq(_board.threads.size(), 2)


func test_switching_layout_mid_stroke_still_finishes_an_enchantment() -> void:
	var p := _screen.finder.best_spot(_flame)
	var threads := p.threads()
	for t: Vector4i in threads.slice(0, -1):
		_hand.drag_cells(Binding.thread_ends(t))
	var ends := Binding.thread_ends(threads[-1])
	_hand.move(_hand.node(ends[0]))
	_hand.press()
	_hand.move(_hand.node(ends[1]))
	_screen._next_layout()
	assert_eq(_board.placed.size(), 1)
	await wait_process_frames(2)
	_hand.release()


func test_flipping_a_shape_that_looks_the_same_does_not_say_it_will_not_fit() -> void:
	_screen._pick(_flame)
	await wait_process_frames(2)
	_screen._flip(_flame)
	assert_ne(_screen.parts.message.text, "Flipped, it doesn’t fit.")


func test_any_node_will_do_where_an_enchantment_says_so() -> void:
	var shape: EnchantmentShape = _flame.duplicate(true)
	shape.types[0] = preload("res://enchanting/rules/any_node.tres")
	for miss: PlacedEnchantment in _board.placements(shape, false):
		assert_does_not_have(_screen.finder.wrong_nodes(miss), miss.cells()[0])
	_board.take_out(0)
	assert_false("anything" in _screen.finder.why_not(shape).to_lower())
