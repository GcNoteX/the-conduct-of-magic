@tool
class_name VillagePlace
extends PlaceDefinition

## Somewhere in the village the player can go once the shop is closed. What it offers is whatever
## is filled in.

## The building on the picture of the village; `position` is where its top left corner goes
@export var building: Texture2D
## The view behind whoever is there
@export var view: Texture2D
## The first evening it is open
@export_range(1, 100) var opens_on_day: int = 1
## How many days until it is there again, for somebody who only passes through. 0 is every day.
@export_range(0, 30) var every_days: int = 0


func is_open_on(day: int) -> bool:
	if day < opens_on_day:
		return false
	return every_days == 0 or (day - opens_on_day) % every_days == 0
