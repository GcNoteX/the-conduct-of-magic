extends GutTest

## The practice screen: every order can be made, and the result is judged correctly

const PRACTICE := preload("res://enchanting/practice/enchanting_practice.tscn")

var practice: EnchantingPractice


func before_each() -> void:
	practice = PRACTICE.instantiate()
	add_child_autofree(practice)


func test_every_order_without_a_heat_rule_can_be_solved() -> void:
	for order in practice.orders:
		if order.heat != PracticeOrder.Heat.ANY:
			continue
		var stock: Dictionary[ReagentDefinition, int] = {}
		for reagent in practice.reagents:
			stock[reagent] = 3
		var design := DesignSolver.solve(order.essence, order.wanted, stock)
		assert_not_null(design, order.describe())
		if design != null:
			assert_eq(order.problem_with(design), "", order.describe())


func test_says_what_is_missing() -> void:
	var order := practice.orders[1]
	var design := EnchantingDesign.new()
	assert_string_contains(order.problem_with(design), "missing")


func test_put_away_and_come_back_keeps_nothing_running() -> void:
	practice.start(practice.orders[0])
	practice.start(practice.orders[3])
	assert_eq(
		practice._screen.board.essence, practice.orders[3].essence, "the newest order is open"
	)
