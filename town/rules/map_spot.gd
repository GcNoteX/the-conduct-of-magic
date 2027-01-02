@tool
class_name MapSpot
extends Resource

## Something on the town map that the player can walk to and use: a place, a quest or a stall

@export var id: StringName = &""
@export var position: Vector2 = Vector2.ZERO
## Only there once this is done (see QuestChoice.marks); empty means always
@export var needs_finished: StringName = &""


func is_there(finished: Array[StringName]) -> bool:
	return needs_finished == &"" or needs_finished in finished
