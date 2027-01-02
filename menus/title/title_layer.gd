@tool
class_name TitleLayer
extends Resource

## One thing in a title picture that is drawn by itself, mostly so it can move a little

enum Motion { STILL, FLICKER, GLOW, DRIFT, RISE }

@export var texture: Texture2D
## Where its top left corner is in the picture
@export var position: Vector2 = Vector2.ZERO
@export var motion: Motion = Motion.STILL
