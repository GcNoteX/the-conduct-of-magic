class_name KingdomBanRule
extends CounterRule

## A kingdom has banned some enchantments for its residents. No papers lift the ban.

@export var kingdom: String = ""
@export var banned: Array[Enchantment] = []


func check(visit: CustomerVisit, _day_number: int) -> String:
	if visit.slip.kingdom != kingdom:
		return ""
	for wanted in visit.slip.enchantments:
		if wanted in banned:
			return "%s is banned in %s" % [wanted.enchantment_name, kingdom]
	return ""
