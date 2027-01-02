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
## Plain items bought for orders that came without one, by their id
@export var items: Dictionary[StringName, int] = {}
@export var shapes: Array[EnchantmentShape] = []
@export var designs: Array[EnchantingDesign] = []
## Everybody still to come in today. The first is at the counter, unless somebody is collecting.
@export var queue: Array[ShopOrder] = []
## The orders that were taken and haven't been handed over yet
@export var orders: Array[ShopOrder] = []
@export var today: DayNotes = DayNotes.new()
## How many of each thing places have left tonight, by place id, in the order of their stock
@export var stock: Dictionary[StringName, PackedInt32Array] = {}
@export var luck: int = 1


func summary() -> String:
	return "Day %d, %d gold" % [day, gold]
