@tool
class_name TownDefinition
extends Resource

## Everything about one town: its map, places, quests and stalls, and how a run starts

@export var map: Texture2D
## The name and compass, drawn over the whole map but left out up close
@export var map_title: Texture2D
@export var patches: Array[MapPatch] = []
@export var terrain: MapTerrain
@export var places: Array[PlaceDefinition] = []
@export var quests: Array[QuestDefinition] = []
@export var stalls: Array[StallSpot] = []
## What people at a stall pay for each enchantment on an item
@export var shape_worth: Dictionary[EnchantmentShape, int] = {}
@export var start: Vector2 = Vector2.ZERO
@export var start_gold: int = 60
@export var start_shapes: Array[EnchantmentShape] = []
@export var player_face: Texture2D


## The quests that are in the game, leaving out drafts
func live_quests() -> Array[QuestDefinition]:
	return quests.filter(func(q: QuestDefinition) -> bool: return not q.is_draft)


## What the house that wins the game costs, or 0 if there is none
func house_price() -> int:
	var out := 0
	for place in places:
		out = maxi(out, place.house_price)
	return out


## What an item usually sells for at a stall
func worth_of(carried: CarriedGoods) -> int:
	var out := carried.goods.worth
	if carried.design != null:
		for shape in carried.design.shapes():
			out += shape_worth.get(shape, 0)
	return out
