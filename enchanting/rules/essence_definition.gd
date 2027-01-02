@tool
class_name EssenceDefinition
extends Resource

## What an object is made of, as far as enchanting goes: how many reagents it takes and what
## special rules it has

@export var id: StringName = &""
@export var display_name: String = ""
## Its rule, in a sentence or two for the player
@export_multiline var summary: String = ""
@export var max_reagents: int = 2
@export var rules: Array[EssenceRule] = []
@export var traits: Array[TraitRule] = []
