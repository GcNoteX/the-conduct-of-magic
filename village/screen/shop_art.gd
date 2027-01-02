@tool
class_name ShopArt
extends Resource

## The drawings the shop and the places in the village are put together from

@export var back: Texture2D
@export var counter: Texture2D
@export var bubble: Texture2D
@export var rule_board: Texture2D
@export var sign_open: Texture2D
@export var sign_closed: Texture2D
@export var paper_villager: Texture2D
@export var paper_garrison: Texture2D
@export var slip_villager: Texture2D
@export var slip_garrison: Texture2D
@export var cloth: Texture2D
@export var purse: Texture2D
@export var notebook: Texture2D
@export var book: Texture2D
@export var jars: Array[JarArt] = []
@export var village: Texture2D
## The uncle's shop on the picture of the village, and where its top left corner goes
@export var shop_building: Texture2D
@export var shop_position: Vector2 = Vector2.ZERO
