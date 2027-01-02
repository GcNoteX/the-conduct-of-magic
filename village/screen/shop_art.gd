@tool
class_name ShopArt
extends Resource

## The drawings the shop, the tables and the map are put together from

@export_group("The shop floor")
@export var room: Texture2D
@export var counter: Texture2D
## Where its top left corner goes in the room
@export var counter_position: Vector2 = Vector2.ZERO
## The small table the player enchants on, and the light that floats over it
@export var enchanting_table: Texture2D
@export var table_lights: Texture2D
@export var bell: Texture2D
@export var small_card_villager: Texture2D
@export var small_card_garrison: Texture2D
@export var jars: Array[JarArt] = []
## How long somebody will wait, from nearly nothing to all of it
@export var candles: Array[Texture2D] = []
@export var purse: Texture2D
@export var notebook: Texture2D
## For the end of the day
@export var page: Texture2D
@export_group("At a table")
## The table and the wall, with a hole where whoever is there can be seen
@export var table_front: Texture2D
@export var table_window: Texture2D
@export var bubble: Texture2D
@export var mat: Texture2D
@export var rulebook: Texture2D
@export var small_rulebook: Texture2D
@export var glass: Texture2D
@export var card_villager: Texture2D
@export var card_garrison: Texture2D
@export var plaque_back: Texture2D
@export var book: Texture2D
@export_group("The map")
@export var ground: Texture2D
## How many pixels of a building go in one of the map
@export var map_detail: float = 1.0
## The pin that shows where the player is
@export var map_player: Texture2D
## Ribbons for the names of places, the shop, and places that have just opened
@export var map_tag: Texture2D
@export var map_tag_shop: Texture2D
@export var map_tag_new: Texture2D
## The uncle's shop, where its top left corner goes, and where the player stands to go in
@export var shop_building: Texture2D
@export var shop_position: Vector2 = Vector2.ZERO
@export var shop_door: Vector2 = Vector2.ZERO
