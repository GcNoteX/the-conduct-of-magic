@tool
class_name QuestStep
extends Resource

## One conversation in a quest, and the ways the player can answer it

## What the person says
@export_multiline var words: String = ""
## What the player has to do, for the list in the sidebar
@export var task: String = ""
## With more than one, the player picks, and the others can't happen any more
@export var choices: Array[QuestChoice] = []
