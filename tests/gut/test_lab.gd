extends GutTest

## The Lab (plan 0013): a limited stock of materials, every woven item, practice commissions,
## restocking and delivering, and the table's weaving step on its items.

const LAB_SCENE := preload("res://lab/lab.tscn")
const SETUP := preload("res://lab/lab_setup.tres")

var lab: Lab


func before_each() -> void:
	lab = LAB_SCENE.instantiate()
	add_child_autofree(lab)


func test_the_lab_starts_with_a_limited_stock_and_practice_jobs() -> void:
	var p := lab.player
	for m in SETUP.materials:
		assert_eq(p.get_material_count(m), SETUP.materials[m])
	assert_eq(p.commissions.size(), SETUP.practice.size())
	assert_eq(p.items.size(), SETUP.items.size() + SETUP.practice.size())
	assert_true(lab.table.is_weaving(), "the first item opens on the weaving screen")


func test_restock_fills_materials_back_up() -> void:
	var m: EnchantmentMaterialDefinition = SETUP.materials.keys()[0]
	lab.player.remove_material(m, 3)
	lab.restock()
	assert_eq(lab.player.get_material_count(m), SETUP.materials[m])


func test_sealing_a_weave_opens_the_board_and_reweaving_goes_back() -> void:
	var t := lab.table
	t._weaving.suggest()
	assert_eq(t._weaving.seal(), "")
	assert_false(t.is_weaving())
	assert_not_null(t.board)
	assert_not_null(t.board.item.woven_map)
	t.reweave()
	assert_true(t.is_weaving())
	assert_null(t.open_item().woven_map)


func test_delivering_a_practice_item_pays_for_what_was_done() -> void:
	var c: Commission = lab.player.commissions[0]
	var index := lab.player.items.find(c.item)
	lab.table._on_item_picked(index)
	assert_eq(lab.open_commission(), c)
	assert_eq(lab.deliver(), 0, "nothing carved, nothing paid")
	assert_true(c.collected)
	assert_false(c.item in lab.player.items)


func test_deliver_refuses_items_that_are_not_practice_jobs() -> void:
	lab.table._on_item_picked(0)
	assert_null(lab.open_commission())
	assert_eq(lab.deliver(), -1)


func test_a_new_customer_asks_only_for_enchantments_that_fit() -> void:
	var before := lab.player.commissions.size()
	var c := lab.new_customer()
	assert_eq(lab.player.commissions.size(), before + 1)
	assert_false(c.visit.slip.enchantments.is_empty(), "they ask for at least one enchantment")
	assert_eq(lab.table.open_item(), c.item, "their item opens on the table")
	assert_true(lab.table.is_weaving())
	var t := lab.table
	t._weaving.set_resolution(WeavingScreen.RESOLUTIONS.find(SETUP.check_resolution))
	t._weaving.suggest()
	assert_eq(t._weaving.seal(), "")
	var wanted := c.visit.slip.enchantments
	assert_eq(
		AutoCarver.best_order(c.item, wanted, SETUP.shown_materials()).size(),
		wanted.size(),
		"Suggest leaves room to carve the whole job"
	)


func test_a_whole_job_from_new_customer_to_full_pay() -> void:
	lab._rng.seed = 11
	var c := lab.new_customer()
	var t := lab.table
	t._weaving.suggest()
	assert_eq(t._weaving.seal(), "")
	var carver := AutoCarver.new(t.board, SETUP.shown_materials())
	var wanted := c.visit.slip.enchantments
	for e in AutoCarver.best_order(c.item, wanted, SETUP.shown_materials()):
		assert_not_null(carver.carve(e), "%s carves: %s" % [e.enchantment_name, carver.last_error])
	assert_eq(lab.deliver(), c.visit.slip.payment, "everything they asked for is there")
	assert_eq(lab.player.money, c.visit.slip.payment)
