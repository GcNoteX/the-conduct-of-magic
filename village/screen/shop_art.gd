@tool
class_name ShopArt
extends Resource

## The drawings the shop, the tables and the map are put together from

@export_group("The shop floor")
@export var room: Texture2D
@export var table: Texture2D
## Where the top left corner of each goes in the room
@export var table_position: Vector2 = Vector2.ZERO
@export var block: Texture2D
@export var block_position: Vector2 = Vector2.ZERO
@export var bench: Texture2D
@export var bench_position: Vector2 = Vector2.ZERO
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
@export var card_villager: Texture2D
@export var card_garrison: Texture2D
@export var plaque_yes: Texture2D
@export var plaque_no: Texture2D
@export var plaque_later: Texture2D
@export var book: Texture2D
@export_group("The map")
@export var ground: Texture2D
## The uncle's shop, where its top left corner goes, and where the player stands to go in
@export var shop_building: Texture2D
@export var shop_position: Vector2 = Vector2.ZERO
@export var shop_door: Vector2 = Vector2.ZERO
