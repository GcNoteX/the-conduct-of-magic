class_name PlaceDefinition
extends Resource

## A place on the map the player can go into. What it offers is whatever is filled in here.

@export var id: StringName = &""
@export var display_name: String = ""
@export var position: Vector2 = Vector2.ZERO
@export var keeper: PersonDefinition
@export_multiline var greeting: String = ""
@export var stock: Array[StockLine] = []
@export var lessons: Array[LessonDefinition] = []
## Whether the player can sleep here, which brings energy back faster than resting outdoors
@export var has_beds: bool = false
## The house that wins the game, or 0 if nothing is for sale
@export var house_price: int = 0
