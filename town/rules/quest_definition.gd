@tool
class_name QuestDefinition
extends MapSpot

## A quest planned by hand: somebody on the map with something going on. It waits for the player,
## goes through its steps once, and leaves something changed.

@export var title: String = ""
@export var person: PersonDefinition
## What people in town say about it before the player has been there
@export_multiline var rumour: String = ""
@export var steps: Array[QuestStep] = []
## Still being written: it isn't in the game yet
@export var is_draft: bool = false
