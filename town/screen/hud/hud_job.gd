class_name HudJob
extends RefCounted

## One line in the list of quests and requests: what to do, for whom, and what a click does

var text: String
var person: PersonDefinition
var action: Callable


static func create(
	new_text: String, new_person: PersonDefinition, new_action: Callable
) -> HudJob:
	var out := HudJob.new()
	out.text = new_text
	out.person = new_person
	out.action = new_action
	return out
