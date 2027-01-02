@tool
class_name GoodsDefinition
extends Resource

## Something that can be bought and carried: a plain item to enchant, a reagent, or timber

enum Kind { NONE, DAGGER, SHIELD, RING, AMULET }

const KIND_NAMES: Dictionary[Kind, String] = {
	Kind.NONE: "something",
	Kind.DAGGER: "a dagger",
	Kind.SHIELD: "a shield",
	Kind.RING: "a ring",
	Kind.AMULET: "an amulet",
}

@export var id: StringName = &""
@export var display_name: String = ""
@export var icon: Texture2D
@export var kind: Kind = Kind.NONE
## What people at a stall pay for the item itself, before what was enchanted on it
@export var worth: int = 0
## What the item is made of, if it can be enchanted
@export var essence: EssenceDefinition
## Set if this is a reagent
@export var reagent: ReagentDefinition
## How many places one of them, or one stack, takes in the bag
## Whether it is a weapon, which the village shop may only enchant for the garrison
@export var is_weapon: bool = false
@export_range(1, 4) var slots: int = 1
## How many go in one stack
@export_range(1, 20) var stack: int = 1


## What to call it with a count, such as "an iron dagger" or "4 timber"
func counted(count: int) -> String:
	var low := display_name.to_lower()
	if count != 1 or stack > 1:
		return "%d %s" % [count, low]
	return ("an " if low[0] in "aeiou" else "a ") + low
