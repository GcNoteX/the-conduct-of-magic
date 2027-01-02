class_name MakeableSearch
extends Node

## Works out which enchantments the player's reagents could make on an item at all, trying every
## row of them a little each frame so that nothing freezes

## Something more is known about at least one enchantment
signal found_out

enum Answer { NOT_KNOWN_YET, YES, NO }

## How much of each frame it may take
const MICROSECONDS := 2000

var _essence: EssenceDefinition
var _answers: Dictionary[EnchantmentShape, Answer] = {}
var _rows: Array[Array] = []
var _row := 0
var _stock: Dictionary[ReagentDefinition, int] = {}
## The enchantments still to try on the row it has come to
var _left: Array[EnchantmentShape] = []


func _ready() -> void:
	set_process(false)


func start(
	essence: EssenceDefinition,
	shapes: Array[EnchantmentShape],
	stock: Dictionary[ReagentDefinition, int]
) -> void:
	_essence = essence
	_stock = stock.duplicate()
	_answers.clear()
	for shape in shapes:
		_answers[shape] = Answer.NOT_KNOWN_YET
	var reagents: Array[ReagentDefinition] = []
	for reagent in _stock:
		if _stock[reagent] > 0:
			reagents.append(reagent)
	_rows = DesignSolver.rows(essence, reagents)
	_row = 0
	_left = _unanswered()
	set_process(true)


func answer(shape: EnchantmentShape) -> Answer:
	return _answers.get(shape, Answer.NOT_KNOWN_YET)


func is_done() -> bool:
	return _unanswered().is_empty()


## True once it is sure that nothing at all can be made
func is_hopeless() -> bool:
	return (
		not _answers.is_empty()
		and _answers.values().all(func(a: Answer) -> bool: return a == Answer.NO)
	)


func _process(_delta: float) -> void:
	work(MICROSECONDS)


## Carries on for about this long
func work(microseconds: int) -> void:
	var until := Time.get_ticks_usec() + microseconds
	var has_news := false
	while not is_done() and Time.get_ticks_usec() < until:
		has_news = _try_next() or has_news
	if is_done():
		set_process(false)
	if has_news:
		found_out.emit()


## Tries one enchantment on one row. Returns whether that settled anything.
func _try_next() -> bool:
	if _left.is_empty():
		_row += 1
		_left = _unanswered()
	if _row >= _rows.size():
		for shape in _unanswered():
			_answers[shape] = Answer.NO
		return true
	var row: Array[ReagentDefinition] = []
	row.assign(_rows[_row])
	var cost := EnchantingDesign.count(row)
	if cost.keys().any(func(r: ReagentDefinition) -> bool: return cost[r] > _stock[r]):
		_left.clear()
		return false
	var shape: EnchantmentShape = _left.pop_back()
	var wish := EnchantingWish.new()
	wish.wanted = [shape]
	if DesignSolver.solve_row(_essence, wish, row) == null:
		return false
	_answers[shape] = Answer.YES
	return true


func _unanswered() -> Array[EnchantmentShape]:
	var out: Array[EnchantmentShape] = []
	for shape in _answers:
		if _answers[shape] == Answer.NOT_KNOWN_YET:
			out.append(shape)
	return out
