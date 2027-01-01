@tool
class_name StallRequest
extends Resource

## Something a visitor asked the player to make. They come back for it at the same stall.

@export var need: VisitorNeed
@export var spot: StallSpot
## When it was written down, in minutes since the start
@export var asked_at: float = 0.0
