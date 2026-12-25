class_name CounterRule
extends Resource

## One rule in the counter's rulebook. Subclasses say how a visit can break it.

## The rule as written in the rulebook
@export_multiline var description: String = ""
## The first day the rule applies, counting from 1. Before then the rulebook doesn't list it.
@export var from_day: int = 1


## Whether the rule applies on the given day
func is_in_force(day_number: int) -> bool:
	return day_number >= from_day


## Why the visit breaks this rule on the given day, or "" if it doesn't
func check(_visit: CustomerVisit, _day_number: int) -> String:
	return ""
