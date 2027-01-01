class_name TownStart
extends Resource

## A prepared start for testing the town, such as 500 gold on day 5. Make one in
## town/dev/starts and it shows up under the list of runs in debug builds. Runs can be kept
## there too, as .json files (see TestStartsBox).

const MINUTES := 60.0

@export var title: String = ""
@export_range(1, 60) var day: int = 1
@export_range(6.0, 23.5, 0.5) var hour: float = 8.0
@export var gold: int = 60
## The id of the place to start at, or empty for the usual spot
@export var place: StringName = &""
@export var goods: Dictionary[GoodsDefinition, int] = {}
## Enchantments the player knows on top of the usual ones
@export var also_knows: Array[EnchantmentShape] = []


func to_run(town: TownDefinition) -> TownRun:
	var run := TownSession.new(town).run
	run.minutes = (day - 1) * TownClock.DAY + hour * MINUTES
	run.gold = gold
	for spot in town.places:
		if spot.id == place:
			run.position = spot.position
	for thing in goods:
		run.bag.add(thing, goods[thing])
	for shape in also_knows:
		if shape not in run.shapes:
			run.shapes.append(shape)
	return run
