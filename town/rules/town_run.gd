class_name TownRun
extends Resource

## Everything about one run of the town prototype that has to be saved. Like SaveGame, its
## exports are saved state rather than designer settings.

## Bump when a change makes older saves unreadable. Saves from another version aren't loaded.
const FORMAT_VERSION := 1

@export var format_version: int = FORMAT_VERSION
## Minutes since midnight of day 1
@export var minutes: float = TownClock.START
@export var gold: int = 0
@export var energy: float = TownTravel.FULL_ENERGY
@export var position: Vector2 = Vector2.ZERO
@export var bag: TownBag = TownBag.new()
@export var shapes: Array[EnchantmentShape] = []
@export var designs: Array[EnchantingDesign] = []
## Requests somebody is asking for or that were agreed to
@export var requests: Array[TownRequest] = []
## The day each request last ended, by its id
@export var last_ended: Dictionary[StringName, int] = {}
## Work done for good, such as mending the bridge
@export var finished: Array[StringName] = []
## How many of each thing places have left, by place id, in the order of their stock
@export var stock: Dictionary[StringName, PackedInt32Array] = {}
@export var helped: int = 0
@export var missed: int = 0
@export var earned: int = 0
@export var spent: int = 0
## The time the house was bought, or 0
@export var house_bought_at: float = 0.0
@export var luck: int = 1


func summary() -> String:
	return "Day %d, %d gold" % [TownClock.day_of(minutes), gold]
