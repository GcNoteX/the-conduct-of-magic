@tool
class_name MapPatch
extends Resource

## A piece of picture lying over the map, before or after something is done

## What the story tool calls it, or "" for the name of the picture. Players never see it.
@export var display_name: String = ""
@export var texture: Texture2D
## Where it lies, in map units
@export var area: Rect2 = Rect2()
## Gone once this is done (see QuestChoice.marks); empty means never
@export var until_finished: StringName = &""
## Only there once this is done; empty means from the start
@export var from_finished: StringName = &""


func is_shown(finished: Array[StringName]) -> bool:
	if until_finished != &"" and until_finished in finished:
		return false
	return from_finished == &"" or from_finished in finished
