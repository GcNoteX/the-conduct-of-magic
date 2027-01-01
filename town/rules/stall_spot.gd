@tool
class_name StallSpot
extends MapSpot

## Somewhere the player can set up a stall, and who comes by there

@export var display_name: String = ""
## What is behind the customers
@export var backdrop: Texture2D
@export var visitors: Array[VisitorNeed] = []
