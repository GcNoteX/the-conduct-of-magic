@tool
class_name PersonDefinition
extends Resource

## Somebody in town: who they are and what they look like

@export var id: StringName = &""
@export var display_name: String = ""
## What they do, such as "Guard at the north gate"
@export var calling: String = ""
@export var portrait: Texture2D
## Small picture for the map
@export var face: Texture2D
## Cut out from the waist up, for standing at the stall
@export var figure: Texture2D
