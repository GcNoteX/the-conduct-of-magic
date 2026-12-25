class_name LabSetup
extends DemoSetup
## What the Lab starts with (plan 0013): a DemoSetup's money, materials, items and enchantments,
## plus practice commissions. Each practice commission brings its own copy of its item.

## Layouts a checked Suggest tries for each made-up job. One is Suggest's first, steady layout,
## which the weaving screen's Suggest also tries first, so the player's Suggest is sure to find
## room for the job.
const JOB_TRIES := 1
## Items a made-up customer looks through for one that takes at least one enchantment
const ITEM_TRIES := 8

## Practice jobs: who asks, for which enchantments, on which item, and what they'd pay
@export var practice: Array[CommissionSlip] = []
## Names for the customers New customer makes up
@export var customer_names: Array[String] = []
## What a made-up customer offers for each enchantment they ask for
@export var pay_per_enchantment: int = 40
## The most enchantments a made-up customer asks for
@export_range(1, 4) var max_wanted: int = 2
## The resolution a made-up job is checked at: Suggest there must leave room to carve all of it
@export var check_resolution: WeaveResolution = preload("res://weaving/resolutions/even.tres")


## A Lab player: the setup's player, with a commission and an item for each practice job
func create_lab_player() -> Player:
	var p := create_player()
	# Number each item among its own kind ("Kite shield #2"), not by its place in the list
	var plain := p.items.duplicate()
	p.items.clear()
	for inst in plain:
		inst.id = _next_id(p, inst.definition)
		p.items.append(inst)
	for slip in practice:
		var inst := ItemInstance.new()
		inst.id = _next_id(p, slip.item)
		inst.definition = slip.item
		p.items.append(inst)
		var visit := CustomerVisit.new()
		visit.slip = slip
		p.commissions.append(Commission.create(visit, inst, 1))
	return p


## Makes up a practice job on a random item, asking only for enchantments that a checked Suggest
## at `check_resolution` leaves room to carve together, and gives the player the item and the
## commission. Returns the commission.
func add_random_job(p: Player, rng: RandomNumberGenerator) -> Commission:
	var slip := CommissionSlip.new()
	slip.customer_name = (
		customer_names[rng.randi_range(0, customer_names.size() - 1)]
		if not customer_names.is_empty()
		else "A customer"
	)
	var count := rng.randi_range(1, max_wanted)
	for i in ITEM_TRIES:
		slip.item = items[rng.randi_range(0, items.size() - 1)]
		slip.enchantments = _fitting_enchantments(slip.item, count, rng)
		if not slip.enchantments.is_empty():
			break
	var wanted := slip.enchantments
	slip.payment = pay_per_enchantment * wanted.size()
	var inst := ItemInstance.new()
	inst.id = _next_id(p, slip.item)
	inst.definition = slip.item
	p.items.append(inst)
	var visit := CustomerVisit.new()
	visit.slip = slip
	var c := Commission.create(visit, inst, 1)
	p.commissions.append(c)
	return c


## An id for a new `def` the player is given, numbered after the ones of that kind they hold
func _next_id(p: Player, def: ItemDefinition) -> StringName:
	var count := 1
	for inst in p.items:
		if inst.definition == def:
			count += 1
	return StringName("%s_%d" % [def.id, count])


## Up to `count` enchantments, picked at random, that a checked Suggest on `item` leaves room to
## carve together
func _fitting_enchantments(
	item: EnchantableItemDefinition, count: int, rng: RandomNumberGenerator
) -> Array[Enchantment]:
	var pool := enchantments.duplicate()
	var wanted: Array[Enchantment] = []
	while wanted.size() < count and not pool.is_empty():
		var e: Enchantment = pool.pop_at(rng.randi_range(0, pool.size() - 1))
		var trial: Array[Enchantment] = wanted.duplicate()
		trial.append(e)
		var weaver := Weaver.new(item, check_resolution)
		if weaver.suggest_checked(trial, shown_materials(), rng, JOB_TRIES) == trial.size():
			wanted = trial
	return wanted


## Fills every starting material back up to its starting count, leaving any extra alone
func restock(p: Player) -> void:
	for m in materials:
		var missing := materials[m] - p.get_material_count(m)
		if missing > 0:
			p.add_material(m, missing)
