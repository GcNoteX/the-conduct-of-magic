class_name TownDefinition
extends Resource

## Everything about one town: its map, places, people's requests, and how a run starts

@export var map: Texture2D
## The name and compass, drawn over the whole map but left out up close
@export var map_title: Texture2D
@export var patches: Array[MapPatch] = []
@export var terrain: MapTerrain
@export var places: Array[PlaceDefinition] = []
@export var requests: Array[RequestDefinition] = []
## Requests that are there from the first morning
@export var opening_requests: Array[RequestDefinition] = []
## How many people ask for something at once
@export var asking_at_once: int = 5
## Days before the same person may ask for the same thing again
@export var days_between_repeats: int = 4
@export var start: Vector2 = Vector2.ZERO
@export var start_gold: int = 60
@export var start_shapes: Array[EnchantmentShape] = []
@export var player_face: Texture2D
