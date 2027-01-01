@tool
class_name StoryField
extends RefCounted

## Describes how one property is written in the story tool: its name for people, a line of help,
## and which kind of field it gets. StoryFields lists them all.

enum Kind {
	LINE,
	TEXT,
	NUMBER,
	SWITCH,
	PERSON,
	PICTURE,
	WANTED,
	SHAPE,
	MARK,
	MARKS,
	PARTS,
	STALLS,
	PLACE,
	ID,
}

var property: StringName
var kind: Kind
var label: String
## Shown in the field while it's empty
var help: String
## For pictures: what the files' names start with
var prefix := ""


func _init(
	new_property: StringName, new_kind: Kind, new_label: String, new_help: String = ""
) -> void:
	property = new_property
	kind = new_kind
	label = new_label
	help = new_help


func with_prefix(new_prefix: String) -> StoryField:
	prefix = new_prefix
	return self
