@tool
class_name VisitorNeed
extends Resource

## Something one person may come to a stall for. They say it in their own words, and the player
## works out what would do.

enum Part { MORNING = 1, AFTERNOON = 2, EVENING = 4 }

@export var id: StringName = &""
@export var person: PersonDefinition
@export_multiline var words: String = ""
## What they add when offered the right kind of item that does the wrong thing
@export var hint: String = ""
@export var thanks: String = ""
@export var wanted: WantedGoods
## How much more than usual they pay, in percent
@export var tip: int = 0
## When in the day they may come
@export_flags("Morning:1", "Afternoon:2", "Evening:4") var parts: int = 7
## Only comes once this is done (see QuestChoice.marks); empty means always
@export var needs_finished: StringName = &""
