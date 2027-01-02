@tool
class_name PersonPart
extends Resource

## A body or a head drawn so that it fits any other. Visitors to the shop are put together from one
## of each, so a few drawings make a great many people.

## Every drawing of it: its clothes or hair in each colour, for one skin after another
@export var drawings: Array[Texture2D] = []
## How many colours each skin comes in
@export var colours: int = 1
## The skins it is drawn in, as numbers that are the same for every part
@export var skins: PackedInt32Array = [0]
## Where the drawing goes from the middle of the counter's edge, or from the neck for a head
@export var offset: Vector2 = Vector2.ZERO
## How far above the counter the neck is. Only for bodies.
@export var neck: float = 0.0


func drawing(skin: int, colour: int) -> Texture2D:
	return drawings[maxi(skins.find(skin), 0) * colours + colour % colours]
