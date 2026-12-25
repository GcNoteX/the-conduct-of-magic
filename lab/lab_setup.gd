class_name LabSetup
extends DemoSetup
## What the Lab starts with (plan 0013): a DemoSetup's money, materials, items and enchantments,
## plus practice commissions. Each practice commission brings its own copy of its item.

## Practice jobs: who asks, for which enchantments, on which item, and what they'd pay
@export var practice: Array[CommissionSlip] = []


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


## Fills every starting material back up to its starting count, leaving any extra alone
func restock(p: Player) -> void:
	for m in materials:
		var missing := materials[m] - p.get_material_count(m)
		if missing > 0:
			p.add_material(m, missing)
