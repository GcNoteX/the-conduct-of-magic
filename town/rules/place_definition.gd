@tool
class_name PlaceDefinition
extends MapSpot

## A place on the map the player can go into. What it offers is whatever is filled in here.

@export var display_name: String = ""
@export var keeper: PersonDefinition
@export_multiline var greeting: String = ""
@export var stock: Array[StockLine] = []
@export var lessons: Array[LessonDefinition] = []
## Whether the player can sleep here, which brings energy back faster than resting outdoors
@export var has_beds: bool = false
## Whether the keeper passes on what people say about quests the player hasn't come across
@export var has_rumours: bool = false
## The house that wins the game, or 0 if nothing is for sale
@export var house_price: int = 0
## What the house is called, and what its keeper says, once the player has bought it
@export var owned_name: String = ""
@export_multiline var owned_greeting: String = ""
