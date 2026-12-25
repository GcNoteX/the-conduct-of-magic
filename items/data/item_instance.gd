class_name ItemInstance
extends Resource

## One physical item the player holds: which definition it is, plus its own mutable state.

@export var id: StringName
@export var definition: ItemDefinition

# Optional runtime state (composition)
@export var inspectable_state: InspectableState = null
@export var enchantment_graph_state: GraphState = null
## The map this item was woven into, or null while it's unwoven (or has a fixed map)
@export var woven_map: HexMapDefinition = null


## The map to inscribe on: its woven map, else its definition's fixed map, else null
func get_map() -> HexMapDefinition:
	if woven_map:
		return woven_map
	var def := definition as EnchantableItemDefinition
	return def.map_template if def else null


## Whether this item still has to be woven before it can be inscribed
func needs_weaving() -> bool:
	var def := definition as EnchantableItemDefinition
	return woven_map == null and def != null and def.needs_weaving()


## Whether it can be woven again: it was woven, and nothing on it is committed yet
func can_reweave() -> bool:
	if woven_map == null:
		return false
	if enchantment_graph_state == null:
		return true
	for p in enchantment_graph_state.placements:
		if p.committed:
			return false
	return true


## The committed enchantments and what they do, or "nothing"
func carved_effects() -> String:
	if enchantment_graph_state == null:
		return "nothing"
	var effects: Array[String] = []
	for p in enchantment_graph_state.placements:
		if p.committed:
			effects.append(
				"%s (%s)" % [p.enchantment.enchantment_name, p.enchantment.effect_description]
			)
	return ", ".join(effects) if not effects.is_empty() else "nothing"
