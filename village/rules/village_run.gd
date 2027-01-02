@tool
class_name VillageRun
extends Resource

## Everything about one run of the village that has to be saved. Like SaveGame, its exports are
## saved state rather than designer settings.

enum Stage { SHOP, VILLAGE }

@export var day: int = 1
## The shop is open by day, and the village after it closes
@export var stage: Stage = Stage.SHOP
@export var gold: int = 0
## How much of each reagent is in the jars, by its id
@export var reagents: Dictionary[StringName, int] = {}
## Plain items bought for people who come without one, by their id
@export var items: Dictionary[StringName, int] = {}
@export var shapes: Array[EnchantmentShape] = []
@export var designs: Array[EnchantingDesign] = []
## Everybody still to come in today
@export var queue: Array[ShopOrder] = []
## Everybody in the shop now
@export var inside: Array[ShopOrder] = []
@export var today: DayNotes = DayNotes.new()
## How many of each thing places have left tonight, by place id, in the order of their stock
@export var stock: Dictionary[StringName, PackedInt32Array] = {}
@export var luck: int = 1

## Whoever the player said yes to, or null
var job: ShopOrder:
	get:
		for visitor in inside:
			if visitor.is_taken:
				return visitor
		return null


func summary() -> String:
	return "Day %d, %d gold" % [day, gold]


## Whose turn it is at the counter: whoever the job is for, or else has been there longest
func first_in_line() -> ShopOrder:
	if job != null or inside.is_empty():
		return job
	return inside[0]
