class_name ShapeShelf
extends VBoxContainer

## The enchantments the player knows, as cards to copy from. A layout chooses how they lie: a grid
## of tiles, a narrow list, or one page at a time.

signal picked(shape: EnchantmentShape)
signal turn_wanted(shape: EnchantmentShape)
signal flip_wanted(shape: EnchantmentShape)

const GRID_COLUMNS := 4
const TITLE := "Draw these on the binding"
const SHORT_TITLE := "Draw these"
const PAGE_TITLE := "Enchantments you know"

var form := ShapeCard.Form.TILE:
	set(value):
		form = value
		if is_node_ready():
			_build()

var _shapes: Array[EnchantmentShape] = []
var _cards: Dictionary[EnchantmentShape, ShapeCard] = {}
var _tabs: Dictionary[EnchantmentShape, ShapeCard] = {}
var _turns: Dictionary[EnchantmentShape, int] = {}
var _states: Dictionary[EnchantmentShape, ShapeState] = {}
var _picked: EnchantmentShape
var _page := 0
## What the cards scroll in, if they do
var _scroll: ScrollContainer


func _ready() -> void:
	add_theme_constant_override("separation", 8)


func show_shapes(shapes: Array[EnchantmentShape]) -> void:
	_shapes = shapes.duplicate()
	_turns.clear()
	_states.clear()
	_picked = null
	_page = 0
	_build()


func show_states(
	states: Dictionary[EnchantmentShape, ShapeState], new_picked: EnchantmentShape
) -> void:
	_states = states
	if new_picked != _picked:
		_picked = new_picked
		if _scroll != null and _cards.has(_picked):
			_scroll.ensure_control_visible(_cards[_picked])
		if form == ShapeCard.Form.PAGE and _picked != null and _shapes.find(_picked) != _page:
			_build()
	_show_states()


func turn_of(shape: EnchantmentShape) -> int:
	return _turns.get(shape, 0)


func set_turn(shape: EnchantmentShape, turn: int) -> void:
	_turns[shape] = turn
	if _cards.has(shape):
		_cards[shape].set_turn(turn)
	if _tabs.has(shape):
		_tabs[shape].set_turn(turn)


## Where a shape's card is on the screen, for pointing at it
func card_rect(shape: EnchantmentShape) -> Rect2:
	var at: Control = _cards.get(shape, _tabs.get(shape))
	return at.get_global_rect() if at != null else get_global_rect()


func _build() -> void:
	CandlelitStyles.clear(self)
	if _picked != null:
		_page = maxi(_shapes.find(_picked), 0)
	_cards.clear()
	_tabs.clear()
	_scroll = null
	if form == ShapeCard.Form.PAGE:
		_build_page()
	else:
		var title := TITLE if form == ShapeCard.Form.TILE else SHORT_TITLE
		CandlelitStyles.add_label(self, title, CandlelitStyles.HEADING_LABEL)
		var grid := GridContainer.new()
		grid.columns = GRID_COLUMNS if form == ShapeCard.Form.TILE else 1
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if form == ShapeCard.Form.TILE:
			# The pictures are as tall as there is room for
			grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
			add_child(grid)
		else:
			_scroll = _add_scroll()
			_scroll.add_child(grid)
		for shape in _shapes:
			_cards[shape] = _add_card(grid, shape, form)
		for i in range(_shapes.size(), grid.columns):
			# Keeps one or two cards from stretching across the whole row
			var gap := Control.new()
			gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			grid.add_child(gap)
	_show_states()


func _add_scroll() -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	return scroll


## Small cards for all of them, and a page for the one being looked at
func _build_page() -> void:
	CandlelitStyles.add_label(self, PAGE_TITLE, CandlelitStyles.INK_HEADING_LABEL)
	var tabs := GridContainer.new()
	tabs.columns = GRID_COLUMNS
	add_child(tabs)
	for shape in _shapes:
		_tabs[shape] = _add_card(tabs, shape, ShapeCard.Form.TAB)
	if not _shapes.is_empty():
		_cards[_shapes[_page]] = _add_card(self, _shapes[_page], form)


func _add_card(parent: Node, shape: EnchantmentShape, card_form: ShapeCard.Form) -> ShapeCard:
	var card := ShapeCard.new(shape, card_form)
	card.set_turn(turn_of(shape))
	card.picked.connect(picked.emit)
	card.turn_wanted.connect(turn_wanted.emit)
	card.flip_wanted.connect(flip_wanted.emit)
	parent.add_child(card)
	return card


func _show_states() -> void:
	for shape in _cards:
		if _states.has(shape):
			_cards[shape].show_state(_states[shape], shape == _picked)
	for shape in _tabs:
		if _states.has(shape):
			_tabs[shape].show_state(_states[shape], shape == _shapes[_page])
