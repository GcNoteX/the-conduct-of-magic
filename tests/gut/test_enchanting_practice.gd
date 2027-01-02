extends GutTest

## The practice screen: every order can be made, and the result is judged correctly

const PRACTICE := preload("res://enchanting/practice/enchanting_practice.tscn")

var practice: EnchantingPractice


## Counts instead of going to the main menu
class StayingPractice:
	extends EnchantingPractice

	var times_left := 0

	func _leave() -> void:
		times_left += 1


func before_each() -> void:
	practice = PRACTICE.instantiate()
	add_child_autofree(practice)


func test_every_order_can_be_made() -> void:
	for order in practice.orders:
		var stock: Dictionary[ReagentDefinition, int] = {}
		for reagent in practice.reagents:
			stock[reagent] = 3
		var design := DesignSolver.solve(order.essence, order, stock)
		assert_not_null(design, order.describe())
		if design != null:
			assert_eq(order.problem_with(design), "", order.describe())


func test_says_what_is_missing() -> void:
	var order := practice.orders[1]
	var design := EnchantingDesign.new()
	design.essence = order.essence
	assert_string_contains(order.problem_with(design), "missing")


func test_put_away_and_come_back_keeps_nothing_running() -> void:
	practice.start(practice.orders[0])
	practice.start(practice.orders[3])
	assert_eq(
		practice._screen.board.essence, practice.orders[3].essence, "the newest order is open"
	)


func test_escape_puts_an_item_away_first_and_then_leaves() -> void:
	var order := practice.orders[0]
	practice.hide()
	var staying := StayingPractice.new()
	add_child_autofree(staying)
	staying.start(order)
	var hand := EnchantingHand.new(staying._screen)
	hand.key(KEY_ESCAPE)
	assert_false(staying._screen.visible)
	assert_eq(staying.times_left, 0, "one press does one thing")
	hand.key(KEY_ESCAPE)
	assert_eq(staying.times_left, 1)
