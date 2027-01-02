@tool
class_name WorkshopProblem
extends RefCounted

## Something worth telling about a draft, in plain words

enum Level {
	## It can't be saved like this
	STOP,
	## It can be saved, but probably isn't meant
	WARNING,
	## Good to know
	NOTE,
}

var level := Level.NOTE
var text: String = ""


func _init(new_level: Level, new_text: String) -> void:
	level = new_level
	text = new_text
