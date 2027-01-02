@tool
class_name ReagentDefinition
extends Resource

## Something you insert to grow a binding, such as a ruby

@export var id: StringName = &""
@export var display_name: String = ""
## What it does, in a few words
@export var summary: String = ""
@export var icon: Texture2D
@export var colour: Color = Color.WHITE
@export var growth: GrowthPattern
