class_name PracticeOrder
extends Resource

## One thing to try on the practice screen: an essence, what to put on it, and whether it has to
## come out Heated

enum Heat { ANY, HEATED, NOT_HEATED }

@export var essence: EssenceDefinition
@export var wanted: Array[EnchantmentShape] = []
@export var heat: Heat = Heat.ANY


## What's wrong with a design, or "" if it is what was asked for
func problem_with(design: EnchantingDesign) -> String:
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
	return "%s: %s" % [essence.display_name, describe_wanted()]


func describe_wanted() -> String:
	var names: PackedStringArray = []
	for shape in wanted:
		names.append(shape.display_name)
	var out := ", ".join(names)
	if heat == Heat.HEATED:
		out += ", Heated"
	elif heat == Heat.NOT_HEATED:
		out += ", not Heated"
	return out
