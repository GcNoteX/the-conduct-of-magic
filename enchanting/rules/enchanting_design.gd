@tool
class_name EnchantingDesign
extends Resource

## A finished enchanting that can be repeated: the reagents, in order, and what was drawn

@export var essence: EssenceDefinition
@export var reagents: Array[ReagentDefinition] = []
@export var placed: Array[PlacedEnchantment] = []
@export var traits: Array[TraitRule] = []
## Threads outside the enchantments, which may be what a trait comes from (see Binding.thread)
@export var threads: Array[Vector4i] = []


func shapes() -> Array[EnchantmentShape]:
	var out: Array[EnchantmentShape] = []
	for p in placed:
		out.append(p.shape)
	return out


## Whether it gives exactly the same result as another: same enchantments and traits
func same_result(other: EnchantingDesign) -> bool:
	return (
		essence == other.essence
		and _sorted_ids(shapes()) == _sorted_ids(other.shapes())
		and _sorted_ids(traits) == _sorted_ids(other.traits)
	)


## How many of each reagent it uses
func cost() -> Dictionary[ReagentDefinition, int]:
	return count(reagents)


static func count(row: Array[ReagentDefinition]) -> Dictionary[ReagentDefinition, int]:
	var out: Dictionary[ReagentDefinition, int] = {}
	for reagent in row:
		out[reagent] = out.get(reagent, 0) + 1
	return out


static func _sorted_ids(things: Array) -> Array:
	var out := things.map(func(thing: Resource) -> String: return String(thing.get(&"id")))
	out.sort()
	return out
