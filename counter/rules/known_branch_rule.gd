class_name KnownBranchRule
extends CounterRule

## An adventurer ID must be issued by one of the guild branches the rulebook lists. An ID from any
## other branch is a forgery.

@export var branches: Array[String] = []


func check(visit: CustomerVisit, _day_number: int) -> String:
	var id := visit.adventurer_id
	if id == null or id.branch in branches:
		return ""
	if id.branch == "":
		return "The ID names no guild branch"
	return "The ID is from %s, which isn't a real guild branch" % id.branch
