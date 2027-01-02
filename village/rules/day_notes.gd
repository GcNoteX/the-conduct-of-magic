@tool
class_name DayNotes
extends Resource

## What happened in the shop on one day, for the page shown when it closes

@export var handed_over: int = 0
@export var earned: int = 0
@export var turned_away: int = 0
## Work that broke a rule and was taken all the same
@export var rules_broken: int = 0
@export var fines: int = 0
## People who were turned away for no reason
@export var missed: int = 0
## People who got tired of waiting
@export var gave_up: int = 0
