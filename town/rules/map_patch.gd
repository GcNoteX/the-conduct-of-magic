class_name MapPatch
extends Resource

## A piece of picture lying over the map until something is finished

@export var texture: Texture2D
## Where it lies, in map units
@export var area: Rect2 = Rect2()
@export var until_finished: StringName = &""
