extends GutTest

## The inscribing table names the customer each item is for, and stops once they've collected it,
## however many commissions the player has taken before.

const TABLE_SCENE := preload("res://inscribing/inscribing_table.tscn")
const VISIT := preload("res://counter/demo/visit_01_elsa.tres")

var _table: InscribingTable
var _player: Player


func before_each() -> void:
	_player = Player.new()
	_table = TABLE_SCENE.instantiate()
	_table.solvability_check = null
	add_child_autofree(_table)
	_table.open(_player, [])


func _take(collected: bool) -> Commission:
	var inst := ItemInstance.new()
	inst.definition = VISIT.slip.item
	var c := Commission.create(VISIT, inst, 1)
	c.collected = collected
	if not collected:
		_player.items.append(inst)
	_player.commissions.append(c)
	return c


func test_names_the_customer_of_an_open_commission() -> void:
	var c := _take(false)
	assert_eq(_table._commission_for(c.item), c)


func test_a_new_commission_is_found_after_earlier_lookups() -> void:
	var first := _take(false)
	assert_eq(_table._commission_for(first.item), first)
	var second := _take(false)
	assert_eq(_table._commission_for(second.item), second, "a commission taken later is found")


func test_a_collected_commission_names_no_one() -> void:
	var c := _take(false)
	assert_eq(_table._commission_for(c.item), c)
	c.collected = true
	assert_null(_table._commission_for(c.item), "collecting needs no new commission to show")


func test_many_old_commissions_dont_confuse_it() -> void:
	for i in 2000:
		_take(true)
	var c := _take(false)
	assert_eq(_table._commission_for(c.item), c)
	assert_null(_table._commission_for(_player.commissions[0].item))


func test_dropping_old_commissions_then_taking_new_ones_is_noticed() -> void:
	var old := _take(true)
	var first := _take(false)
	assert_eq(_table._commission_for(first.item), first)
	_player.commissions.erase(old)
	var second := _take(false)
	assert_eq(_player.commissions.size(), 2, "the same count as before")
	assert_eq(_table._commission_for(second.item), second, "the new commission is found")
