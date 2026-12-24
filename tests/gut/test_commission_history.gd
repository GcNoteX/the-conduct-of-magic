extends GutTest

## Collected commissions are kept for COMMISSION_HISTORY_DAYS days and then dropped, so saves
## don't grow forever (plan 0009). Uncollected ones are always kept, and the collection day
## survives a save and load.

const DAY_SCENE := preload("res://day/day.tscn")
const VISIT := preload("res://counter/demo/visit_01_elsa.tres")
const TEST_PATH := "user://test_commission_history.tres"


func after_all() -> void:
	SaveManager.delete_save(TEST_PATH)


func _commission(player: Player, accepted_day: int, collected_day: int) -> Commission:
	var inst := ItemInstance.new()
	inst.definition = VISIT.slip.item
	player.items.append(inst)
	var c := Commission.create(VISIT, inst, accepted_day)
	player.commissions.append(c)
	if collected_day > 0:
		c.collect(player, collected_day)
	return c


func test_keeps_only_the_last_28_days_of_collections() -> void:
	var p := Player.new()
	for d in range(1, 41):
		_commission(p, d, d + 1)
	p.forget_old_commissions(42)
	assert_eq(p.commissions.size(), Player.COMMISSION_HISTORY_DAYS)
	for c in p.commissions:
		assert_true(42 - c.collected_day <= Player.COMMISSION_HISTORY_DAYS)


func test_uncollected_commissions_are_kept_however_old() -> void:
	var p := Player.new()
	var waiting := _commission(p, 1, 0)
	p.forget_old_commissions(500)
	assert_eq(p.commissions, [waiting] as Array[Commission])


func test_collecting_records_the_day() -> void:
	var p := Player.new()
	var c := _commission(p, 3, 7)
	assert_eq(c.collected_day, 7)
	assert_eq(c.collected_on(), 7)


func test_old_saves_count_collection_as_the_day_after_acceptance() -> void:
	var p := Player.new()
	var c := _commission(p, 5, 0)
	c.collected = true
	assert_eq(c.collected_on(), 6)
	p.forget_old_commissions(6 + Player.COMMISSION_HISTORY_DAYS)
	assert_eq(p.commissions.size(), 1, "kept on the 28th day after")
	p.forget_old_commissions(7 + Player.COMMISSION_HISTORY_DAYS)
	assert_eq(p.commissions.size(), 0, "dropped the day after that")


func test_the_counter_records_the_day_a_customer_collects() -> void:
	var day: Day = DAY_SCENE.instantiate()
	add_child_autofree(day)
	day.counter.accept()
	while not day.is_day_over():
		day.end_side()
	day.start_next_day()
	var c := day.counter.current_return()
	assert_not_null(c, "the customer is back on day 2")
	day.counter.hand_back()
	assert_eq(c.collected_day, 2)


func test_a_new_day_drops_old_collections_and_the_day_survives_a_save() -> void:
	var day: Day = DAY_SCENE.instantiate()
	add_child_autofree(day)
	var old := _commission(day.player, 1, 2)
	var recent := _commission(day.player, 1, 2)
	recent.collected_day = 20
	day.day_number = 2 + Player.COMMISSION_HISTORY_DAYS
	while not day.is_day_over():
		day.end_side()
	day.start_next_day()
	assert_does_not_have(day.player.commissions, old, "collected 29 days ago, so dropped")
	assert_has(day.player.commissions, recent)
	assert_eq(SaveManager.write_save(day.to_save(), TEST_PATH), OK)
	var loaded := SaveManager.read_save(TEST_PATH)
	var days: Array[int] = []
	for c in loaded.player.commissions:
		days.append(c.collected_day)
	assert_has(days, 20, "the collection day is saved")
