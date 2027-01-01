@tool
class_name StoryProblem
extends RefCounted

## Something wrong or unfinished in the story, in plain words, and where to put it right

enum Kind {
	## The player would be stuck, or the game would stop
	BREAKS,
	## Worth a look, but the game carries on
	LOOK,
	## Nothing wrong at all, only good to know
	NOTE,
}

var kind: Kind
var text: String
## The quest, visitor, person, place or picture it's in
var home: Resource
## The thing with the field to change: the home itself, or a step or choice in it
var thing: Resource
var property: StringName


func _init(
	new_kind: Kind, new_text: String, new_home: Resource, new_thing: Resource, field: StringName
) -> void:
	kind = new_kind
	text = new_text
	home = new_home
	thing = new_thing
	property = field


## Whether it's in a quest that isn't in the game yet
func is_in_draft() -> bool:
	return home is QuestDefinition and home.is_draft


## Whether it would trouble a player now
func is_serious() -> bool:
	return kind == Kind.BREAKS and not is_in_draft()
