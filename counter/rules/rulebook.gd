class_name Rulebook
extends Resource

## The counter's rules, in the order the rulebook lists them. A rule can start on a later day, the
## way rules change over time in Papers, Please (design doc §6).

@export var rules: Array[CounterRule] = []


## The rules that apply on the given day, in the rulebook's order
func rules_on(day_number: int) -> Array[CounterRule]:
	var out: Array[CounterRule] = []
	for rule in rules:
		if rule.is_in_force(day_number):
			out.append(rule)
	return out


## The rules that start on the given day
func new_rules_on(day_number: int) -> Array[CounterRule]:
	var out: Array[CounterRule] = []
	for rule in rules:
		if rule.from_day == day_number and day_number > 1:
			out.append(rule)
	return out


## Every reason the visit breaks the rulebook on the given day; empty when it breaks none
func problems(visit: CustomerVisit, day_number: int) -> Array[String]:
	var out: Array[String] = []
	for rule in rules_on(day_number):
		var why := rule.check(visit, day_number)
		if why != "":
			out.append(why)
	return out
