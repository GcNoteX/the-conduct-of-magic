class_name EnchantingScreen
extends Control

## Where the player enchants one item: insert reagents, draw on the board they grow, then press
## Enchant. Designs made before can be made again with one click. This decides what every part
## does; where the parts are is up to an EnchantingLayout.

## Enchanted. The design says which reagents were used and what the item now has.
signal enchanted(design: EnchantingDesign)
## Put away without enchanting. The board keeps what was drawn.
signal put_away

## How long news stays before the next step is shown again
const NEWS_SECONDS := 4.0
const LOSES := " You lose the %s it was made with."
const BACKDROP := Color("120b1c")

var board: EnchantingBoard
## How many of each reagent the player has, including any inserted now
var stock: Dictionary[ReagentDefinition, int] = {}
var parts := EnchantingParts.new()
var finder: PlacementFinder
var history := BoardHistory.new()
## Which enchantments the player's reagents could make at all
var search := MakeableSearch.new()
## The enchantment the player is working towards, if they picked one
var picked: EnchantmentShape
var states: Dictionary[EnchantmentShape, ShapeState] = {}

## What went into the item the last time it was enchanted
var _already_in: Dictionary[ReagentDefinition, int] = {}
var _designs: Array[EnchantingDesign] = []
var _pen: BindingPen
var _zoom: BoardZoom
var _root: Control
var _layout: EnchantingLayout
var _layout_index := -1
## The text size the layout was made for
var _laid_out_at := 0.0
var _guide: GuideBubble
var _options: EnchantingOptionsPanel
var _refresh_queued := false
## Set while the picked enchantment should be shown a certain way round
var _wanted_turn := -1
var _news_left := 0.0
var _sounds := EnchantingSounds.new()


func _ready() -> void:
	theme = CandlelitStyles.THEME
	Settings.register_theme(theme)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	Settings.changed.connect(_on_settings_changed)
	add_child(_sounds)
	add_child(search)
	search.found_out.connect(_queue_refresh)
	enchanted.connect(_sounds.play_enchanted.unbind(1))


## Starts on an item, or goes back to it: `new_board` may already have things drawn on it.
## `brief` says what somebody asked for, if anyone did.
func open(
	title: String,
	brief: String,
	new_board: EnchantingBoard,
	new_stock: Dictionary[ReagentDefinition, int],
	designs: Array[EnchantingDesign]
) -> void:
	_pen.stop()
	if board != null:
		board.changed.disconnect(_queue_refresh)
		board.announced.disconnect(_say)
		board.completed.disconnect(_on_completed)
	board = new_board
	stock = new_stock
	finder = PlacementFinder.new(board)
	picked = null
	_wanted_turn = -1
	_designs = designs.filter(func(d: EnchantingDesign) -> bool: return d.essence == board.essence)
	board.changed.connect(_queue_refresh)
	board.announced.connect(_say)
	board.completed.connect(_on_completed)
	parts.title.text = title
	parts.brief.text = brief
	parts.brief.visible = not brief.is_empty()
	parts.essence.text = board.essence.summary
	parts.explain_traits(board.essence.traits)
	search.start(board.essence, board.known, stock)
	parts.view.show_wells = false
	parts.view.show_board(board)
	parts.shelf.show_shapes(board.known)
	history.watch(board)
	_open_lists()
	_news_left = 0.0
	_sounds.watch(board)
	_refresh()
	_options.hide()
	_guide.stop()
	if not EnchantingOptions.guide_seen():
		_guide.start(EnchantingLesson.new(self).steps(), false)


## For an item that is enchanted already: warns about reagents in it that a new design leaves out,
## as those are lost. Goes before open().
func set_already_in(reagents: Dictionary[ReagentDefinition, int]) -> void:
	_already_in = reagents


## For games where time passes meanwhile. Nothing is shown until this is called.
func show_time(text: String) -> void:
	parts.time.text = text


## Puts an earlier design's reagents in and draws it, in place of what was there
func draw_again(design: EnchantingDesign) -> void:
	_pen.stop()
	history.holding = true
	board.reopen(design)
	history.holding = false
	_pick(null)
	_say("Drawn again. Change it if you like, then press Enchant.")


## Works towards an enchantment, or stops if it is null
func _pick(shape: EnchantmentShape) -> void:
	picked = shape
	_wanted_turn = -1
	_news_left = 0.0
	_queue_refresh()


func _process(delta: float) -> void:
	if _news_left > 0.0:
		_news_left -= delta
		if _news_left <= 0.0:
			_show_next_step()


func _queue_refresh() -> void:
	if not _refresh_queued:
		_refresh_queued = true
		_refresh.call_deferred()


func _say(text: String) -> void:
	parts.message.text = text
	parts.message.add_theme_color_override(&"font_color", CandlelitStyles.BRIGHT_GOLD)
	_news_left = NEWS_SECONDS


func _show_next_step() -> void:
	parts.message.text = NextStep.text(board, states, picked, _pen.is_waiting())
	parts.message.add_theme_color_override(&"font_color", CandlelitStyles.CREAM)


func _refresh() -> void:
	_refresh_queued = false
	if board == null:
		return
	states.clear()
	for shape in board.known:
		states[shape] = ShapeState.of(shape, finder, search)
	if EnchantingOptions.hints() == EnchantingOptions.Hints.ALWAYS and picked == null:
		picked = _next_to_draw()
	parts.tray.refresh(board)
	parts.tools.refresh(board, history, parts.view.show_wells)
	parts.shelf.show_states(states, picked)
	parts.enchant.disabled = not board.can_enchant()
	parts.outcome.text = _outcome_text()
	_refresh_hint()
	if _news_left <= 0.0:
		_show_next_step()


## Shows on the board where the picked enchantment would go, or what is in its way
func _refresh_hint() -> void:
	var view := parts.view
	var no_wrong_nodes: Array[Vector2i] = []
	var is_shown := EnchantingOptions.hints() != EnchantingOptions.Hints.OFF or _guide.is_running()
	var is_pointless := picked == null or states[picked].is_impossible
	if is_pointless or not is_shown or board.binding.nodes.is_empty():
		view.show_hint(null, no_wrong_nodes)
		return
	if not states[picked].problem.is_empty():
		var miss := finder.nearest_miss(picked)
		view.show_hint(miss, finder.wrong_nodes(miss) if miss != null else no_wrong_nodes)
		return
	var spot := finder.best_spot(picked, _wanted_turn, view.hint)
	if spot == null:
		_wanted_turn = -1
		spot = finder.best_spot(picked)
	view.show_hint(spot, no_wrong_nodes)
	parts.shelf.set_turn(picked, spot.turn)


## The first enchantment that isn't on the board yet and would fit
func _next_to_draw() -> EnchantmentShape:
	for shape in board.known:
		if states[shape].fits() and not states[shape].is_on_board:
			return shape
	return null


func _outcome_text() -> String:
	if not board.can_enchant():
		return "Finish at least one enchantment first."
	var names: PackedStringArray = []
	for p in board.placed:
		names.append(p.shape.display_name)
	var out := "It will have %s" % ", ".join(names)
	for t in board.traits():
		out += " and come out %s" % t.display_name
	var loss := _loss_of(board.reagents)
	return "%s.%s" % [out, "" if loss.is_empty() else LOSES % loss]


## The reagents already in the item that enchanting it with these would lose, or nothing
func _loss_of(reagents: Array[ReagentDefinition]) -> String:
	var inserted := EnchantingDesign.count(reagents)
	var lost: PackedStringArray = []
	for reagent in _already_in:
		var gone: int = _already_in[reagent] - inserted.get(reagent, 0)
		if gone > 0:
			lost.append("%d %s" % [gone, reagent.display_name.to_lower()])
	return " and ".join(lost)


func _enchant() -> void:
	if not board.can_enchant():
		return
	_pen.stop()
	_guide.finish()
	enchanted.emit(board.to_design())


func _repeat(design: EnchantingDesign) -> void:
	_pen.stop()
	enchanted.emit(design)


func _put_away() -> void:
	_pen.stop()
	put_away.emit()


func _insert(reagent: ReagentDefinition) -> void:
	if reagent == null:
		return
	var left: int = stock[reagent] - board.reagents.count(reagent)
	if not board.can_insert():
		var most := board.essence.max_reagents
		var what := board.essence.display_name
		_say("%s only takes %d reagents. Take one out first." % [what, most])
		parts.tray.refuse(reagent)
	elif left < 1:
		_say("You have no more %s." % reagent.display_name.to_lower())
		parts.tray.refuse(reagent)
	else:
		_pen.stop()
		_news_left = 0.0
		board.insert(reagent)


func _take_out(index: int) -> void:
	if index < board.reagents.size():
		_pen.stop()
		_news_left = 0.0
		board.take_out(index)


func _clear_threads() -> void:
	_pen.stop()
	board.clear_threads()


func _start_over() -> void:
	_pen.stop()
	history.holding = true
	board.threads.clear()
	board.placed.clear()
	while not board.reagents.is_empty():
		board.take_out(board.reagents.size() - 1)
	history.holding = false
	_pick(null)
	_say("Everything is off. Undo brings it back.")


func _undo() -> void:
	_pen.stop()
	_news_left = 0.0
	history.undo()


func _redo() -> void:
	_pen.stop()
	_news_left = 0.0
	history.redo()


func _toggle_wells() -> void:
	parts.view.show_wells = not parts.view.show_wells
	_queue_refresh()


## Picking the same one again lets go of it
func _on_picked(shape: EnchantmentShape) -> void:
	_pick(null if shape == picked else shape)


## Picks the next one that isn't done yet
func _pick_next() -> void:
	var start := board.known.find(picked)
	for i in board.known.size():
		var shape := board.known[(start + 1 + i) % board.known.size()]
		if not states[shape].is_on_board:
			_pick(shape)
			return


func _toggle_hint() -> void:
	_pick(_next_to_draw() if picked == null else null)
	if picked == null and _next_to_draw() == null:
		_say("None of the enchantments left fits on this binding.")


## Turns the picture. If that enchantment is picked, goes to the next way round that fits.
func _turn(shape: EnchantmentShape) -> void:
	if shape == null:
		return
	var turn := parts.shelf.turn_of(shape)
	var ways := finder.turns(shape)
	if shape == picked and not ways.is_empty():
		var at := ways.find(turn)
		_wanted_turn = ways[(at + 1) % ways.size()]
		_queue_refresh()
	else:
		parts.shelf.set_turn(shape, (turn + 1) % 6 + (6 if turn >= 6 else 0))


func _flip(shape: EnchantmentShape) -> void:
	if shape == null:
		return
	var turn := (parts.shelf.turn_of(shape) + 6) % EnchantmentShape.TURNS
	var like := finder.turn_like(shape, turn) if shape == picked else -1
	if like >= 0:
		if like == parts.shelf.turn_of(shape):
			_say("It looks the same flipped.")
		_wanted_turn = like
		_queue_refresh()
	elif shape != picked:
		parts.shelf.set_turn(shape, turn)
	else:
		_say("Flipped, it doesn’t fit.")


func _on_completed(p: PlacedEnchantment) -> void:
	if p.shape == picked:
		picked = null
		_wanted_turn = -1


func _on_pen_lifted() -> void:
	history.holding = false
	_queue_refresh()


func _on_digit(number: int, takes_out: bool) -> void:
	if takes_out:
		_take_out(number - 1)
	else:
		_insert(parts.tray.numbered(number))


## Stops the nearest thing there is to stop, and only then puts the item away
func step_back() -> void:
	if _options.visible:
		_options.hide()
	elif _pen.is_drawing() or _pen.is_waiting():
		_pen.stop()
	elif picked != null and EnchantingOptions.hints() != EnchantingOptions.Hints.ALWAYS:
		_pick(null)
	else:
		_put_away()


func _replay_guide() -> void:
	_options.hide()
	_guide.start(EnchantingLesson.new(self).steps(), true)
	_queue_refresh()


func _on_settings_changed() -> void:
	var is_same_size := _laid_out_at == Settings.get_text_scale()
	if _layout_index != EnchantingOptions.layout() or not is_same_size:
		_lay_out()
	_queue_refresh()


func _next_layout() -> void:
	EnchantingOptions.set_layout((_layout_index + 1) % EnchantingLayout.NAMES.size())


## Moves every part to where the chosen layout wants it
func _lay_out() -> void:
	_pen.stop()
	_layout_index = EnchantingOptions.layout()
	_laid_out_at = Settings.get_text_scale()
	_layout = EnchantingLayout.create(_layout_index)
	for part in parts.all():
		if part.get_parent() != null:
			part.get_parent().remove_child(part)
		part.custom_minimum_size = Vector2.ZERO
		part.size_flags_vertical = Control.SIZE_FILL
	CandlelitStyles.clear(_root)
	_layout.arrange(_root, parts)
	_open_lists()


func _open_lists() -> void:
	if board != null:
		parts.recipes.open(_designs, stock, _layout.has_slim_tray(), _loss_of)
		parts.tray.open(stock, board.essence.max_reagents, _layout.has_slim_tray())
		_queue_refresh()


func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = BACKDROP
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_pen = BindingPen.new(parts.view)
	add_child(_pen)
	_zoom = BoardZoom.new(parts.view)
	add_child(_zoom)
	_build_buttons()
	_connect_parts()
	_build_keys()
	_lay_out()
	_guide = GuideBubble.new()
	_guide.finished.connect(_on_guide_finished)
	_guide.keep_clear = _things_to_see
	add_child(_guide)
	_options = EnchantingOptionsPanel.new()
	_options.closed.connect(_options.hide)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centre)
	centre.add_child(_options)
	_options.hide()


## What the guide shouldn't lie over
func _things_to_see() -> Array[Rect2]:
	var out: Array[Rect2] = [
		parts.tray.get_global_rect(),
		parts.actions.get_global_rect(),
		parts.title.get_global_rect(),
		parts.help.get_global_rect(),
		parts.brief.get_global_rect(),
		parts.message.get_global_rect(),
	]
	for shape in board.known:
		out.append(parts.shelf.card_rect(shape))
	var view := parts.view
	for cell in board.binding.nodes:
		var at := view.global_position + view.from_threads(Binding.to_point(cell))
		out.append(Rect2(at, Vector2.ZERO).grow(0.3 * view.unit()))
	return out


func _on_guide_finished() -> void:
	EnchantingOptions.set_guide_seen(true)


func _build_buttons() -> void:
	parts.enchant = CandlelitStyles.add_button(
		parts.actions, "Enchant", _enchant, CandlelitStyles.GOLD_BUTTON
	)
	parts.enchant.custom_minimum_size = Vector2(0, 60)
	parts.enchant.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parts.enchant.size_flags_stretch_ratio = 2.0
	parts.put_away = CandlelitStyles.add_button(
		parts.actions, "Put it away", _put_away, CandlelitStyles.LEAVE_BUTTON
	)
	parts.put_away.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	CandlelitStyles.add_button(parts.help, "How does this work?", _replay_guide)
	CandlelitStyles.add_button(
		parts.help, "Options", func() -> void: _options.visible = not _options.visible
	)
	for button: Button in parts.help.get_children():
		button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parts.tools.build(_undo, _redo, _clear_threads, _start_over, _toggle_wells)


func _connect_parts() -> void:
	parts.tray.insert_wanted.connect(_insert)
	parts.tray.take_out_wanted.connect(_take_out)
	parts.shelf.picked.connect(_on_picked)
	parts.shelf.turn_wanted.connect(_turn)
	parts.shelf.flip_wanted.connect(_flip)
	parts.recipes.repeat_wanted.connect(_repeat)
	parts.recipes.draw_wanted.connect(draw_again)
	_pen.started.connect(func() -> void: history.holding = true)
	_pen.lifted.connect(_on_pen_lifted)
	_pen.said.connect(_say)
	history.changed.connect(_queue_refresh)


func _build_keys() -> void:
	var keys := EnchantingKeys.new(self)
	keys.on_digit = _on_digit
	keys.ctrl_actions = {KEY_Z: _undo, KEY_Y: _redo}
	keys.actions = {
		KEY_TAB: _pick_next,
		KEY_H: _toggle_hint,
		KEY_R: func() -> void: _turn(picked),
		KEY_F: func() -> void: _flip(picked),
		KEY_ESCAPE: step_back,
		KEY_EQUAL: _zoom.step.bind(1.0),
		KEY_PLUS: _zoom.step.bind(1.0),
		KEY_KP_ADD: _zoom.step.bind(1.0),
		KEY_MINUS: _zoom.step.bind(-1.0),
		KEY_KP_SUBTRACT: _zoom.step.bind(-1.0),
	}
	if OS.is_debug_build():
		keys.actions[KEY_F4] = _next_layout
	add_child(keys)
