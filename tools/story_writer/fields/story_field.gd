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
	ICON,
	CHOICE,
	OFFERS,
	OFFER,
}

var property: StringName
var kind: Kind
var label: String
## Shown in the field while it's empty
var help: String
## For pictures: what the files' names start with
var prefix := ""
## For numbers: how much the two buttons change it, and how far it can go
var step := 5
var least := 0
var most := 1_000_000
## Whether only the field itself shows, in a row that says what it is and what's wrong with it
var is_bare := false
## Whether it can't be left empty, because the game couldn't name it then
var is_needed := false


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


func within(new_least: int, new_most: int, new_step: int = 1) -> StoryField:
	least = new_least
	most = new_most
	step = new_step
	return self


func bare() -> StoryField:
	is_bare = true
	return self


func needed() -> StoryField:
	is_needed = true
	return self
