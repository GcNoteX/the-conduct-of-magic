class_name TraitWords
extends RefCounted

## Says in plain words what a trait such as Heated is and how an item gets it


static func explain(rule: TraitRule) -> String:
	var element := rule.element.display_name.to_lower()
	return (
		(
			"%s is an extra quality an item can come out with.\n"
			+ "It gets it when %d or more %s triangles are lit.\n"
			+ "A %s triangle has a %s node at a corner. It lights up once threads reach all three"
			+ " corners.\n"
			+ "Spare threads light triangles too, so draw more to get it, or fewer to avoid it."
		)
		% [rule.display_name, rule.wells_needed, element, element, element]
	)


static func explain_all(rules: Array[TraitRule]) -> String:
	var out: PackedStringArray = []
	for rule in rules:
		out.append(explain(rule))
	return "\n\n".join(out)
