@tool
class_name EnchantingWish
extends Resource

## What somebody wants done to an item: enchantments, and whether it has to come out Heated

enum Heat { ANY, HEATED, NOT_HEATED }

## What the item has to be made of, or null if the item is already settled
@export var essence: EssenceDefinition
@export var wanted: Array[EnchantmentShape] = []
@export var heat: Heat = Heat.ANY


## What's wrong with a design, or "" if it is what was asked for
func problem_with(design: EnchantingDesign) -> String:
	if design == null:
		return "It isn’t enchanted."
	if essence != null and design.essence != essence:
		return "It isn’t %s." % essence.display_name.to_lower()
	var have := design.shapes()
	for shape in wanted:
		if shape not in have:
			return "%s is missing." % shape.display_name
	if heat == Heat.HEATED and design.traits.is_empty():
		return "It isn’t Heated."
	if heat == Heat.NOT_HEATED and not design.traits.is_empty():
		return "It came out Heated."
	return ""


func describe() -> String:
	var names: PackedStringArray = []
	for shape in wanted:
		names.append(shape.display_name)
	var out := ", ".join(names)
	if heat == Heat.HEATED:
		out += ", Heated"
	elif heat == Heat.NOT_HEATED:
		out += ", not Heated"
	return out
