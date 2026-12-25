class_name LabSetup
extends DemoSetup
## What the Lab starts with (plan 0013): a DemoSetup's money, materials, items and enchantments,
## plus practice commissions. Each practice commission brings its own copy of its item.

## Practice jobs: who asks, for which enchantments, on which item, and what they'd pay
@export var practice: Array[CommissionSlip] = []
## Names for the customers New customer makes up
@export var customer_names: Array[String] = []
## What a made-up customer offers for each enchantment they ask for
@export var pay_per_enchantment: int = 40
## The most enchantments a made-up customer asks for
@export_range(1, 4) var max_wanted: int = 2
## The resolution a made-up job is checked at: its enchantments must all fit there
@export var check_resolution: WeaveResolution = preload("res://weaving/resolutions/even.tres")


## A Lab player: the setup's player, with a commission and an item for each practice job
func create_lab_player() -> Player:
	var p := create_player()
	for slip in practice:
		var inst := ItemInstance.new()
		inst.id = StringName("%s_%d" % [slip.item.id, p.items.size() + 1])
		inst.definition = slip.item
		p.items.append(inst)
		var visit := CustomerVisit.new()
		visit.slip = slip
		p.commissions.append(Commission.create(visit, inst, 1))
	return p


## Makes up a practice job on a random item, asking only for enchantments that can all fit on
## it, and gives the player the item and the commission. Returns the commission.
func add_random_job(p: Player, rng: RandomNumberGenerator) -> Commission:
	var slip := CommissionSlip.new()
	slip.customer_name = (
		customer_names[rng.randi_range(0, customer_names.size() - 1)]
		if not customer_names.is_empty()
		else "A customer"
	)
	slip.item = items[rng.randi_range(0, items.size() - 1)]
	var pool := enchantments.duplicate()
	var wanted: Array[Enchantment] = []
	var count := rng.randi_range(1, max_wanted)
	while wanted.size() < count and not pool.is_empty():
		var e: Enchantment = pool.pop_at(rng.randi_range(0, pool.size() - 1))
		var trial: Array[Enchantment] = wanted.duplicate()
		trial.append(e)
		var weaver := Weaver.new(slip.item, check_resolution)
		weaver.suggest(trial)
		if SuggestFit.new(weaver, trial).is_full():
			wanted = trial
	slip.enchantments = wanted
	slip.payment = pay_per_enchantment * wanted.size()
	var inst := ItemInstance.new()
	inst.id = StringName("%s_%d" % [slip.item.id, p.items.size() + 1])
	inst.definition = slip.item
	p.items.append(inst)
	var visit := CustomerVisit.new()
	visit.slip = slip
	var c := Commission.create(visit, inst, 1)
	p.commissions.append(c)
	return c


## Fills every starting material back up to its starting count, leaving any extra alone
func restock(p: Player) -> void:
	for m in materials:
		var missing := materials[m] - p.get_material_count(m)
		if missing > 0:
			p.add_material(m, missing)
