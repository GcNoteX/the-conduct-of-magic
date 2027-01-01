@tool
class_name TownRun
extends Resource

## Everything about one run of the town prototype that has to be saved. Like SaveGame, its
## exports are saved state rather than designer settings. Every exported field is saved (see
## TownSaveCodec). When one changes its meaning or its name, add a step to TownSaveSteps.

## Minutes since midnight of day 1
@export var minutes: float = TownClock.START
@export var gold: int = 0
@export var energy: float = TownTravel.FULL_ENERGY
@export var position: Vector2 = Vector2.ZERO
@export var bag: TownBag = TownBag.new()
@export var shapes: Array[EnchantmentShape] = []
@export var designs: Array[EnchantingDesign] = []
## Things visitors to a stall asked the player to make
@export var requests: Array[StallRequest] = []
## When each person last came to a stall, by their id
@export var last_seen: Dictionary[StringName, float] = {}
## The day each need last came up at a stall, by its id
@export var last_needed: Dictionary[StringName, int] = {}
## The answers given in each quest the player has come across, by its id: which choice of each step
@export var quest_answers: Dictionary[StringName, PackedInt32Array] = {}
## What is done for good, such as mending the bridge (see QuestChoice.marks)
@export var finished: Array[StringName] = []
## How many of each thing places have left, by place id, in the order of their stock
@export var stock: Dictionary[StringName, PackedInt32Array] = {}
## How many things were sold at a stall
@export var sold: int = 0
@export var earned: int = 0
@export var spent: int = 0
## The time the house was bought, or 0
@export var house_bought_at: float = 0.0
@export var luck: int = 1
## Real time spent playing, for the list of runs
@export var seconds_played: float = 0.0


func summary() -> String:
	return "Day %d, %d gold" % [TownClock.day_of(minutes), gold]


## What something on the map is called now: a person by their name, and a house by whose it is
func name_of(spot: MapSpot) -> String:
	if spot is QuestDefinition:
		return (spot as QuestDefinition).person.display_name
	if (
		spot is PlaceDefinition
		and (spot as PlaceDefinition).house_price > 0
		and house_bought_at > 0.0
	):
		return (spot as PlaceDefinition).owned_name
	return spot.get(&"display_name")
