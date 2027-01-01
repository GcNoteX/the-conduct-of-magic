class_name GoodsDefinition
extends Resource

## Something that can be bought and carried: a plain item to enchant, a reagent, or timber

@export var id: StringName = &""
@export var display_name: String = ""
@export var icon: Texture2D
## What the item is made of, if it can be enchanted
@export var essence: EssenceDefinition
## Set if this is a reagent
@export var reagent: ReagentDefinition
## How many places one of them, or one stack, takes in the bag
@export_range(1, 4) var slots: int = 1
## How many go in one stack
@export_range(1, 20) var stack: int = 1


## What to call it with a count, such as "an iron dagger" or "4 timber"
func counted(count: int) -> String:
	var low := display_name.to_lower()
	if count != 1 or stack > 1:
		return "%d %s" % [count, low]
	return ("an " if low[0] in "aeiou" else "a ") + low
