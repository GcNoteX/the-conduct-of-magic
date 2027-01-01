@tool
class_name StockLine
extends Resource

## One thing a place sells: what, for how much, and how many it has each morning

@export var goods: GoodsDefinition
@export var price: int = 10
@export var each_morning: int = 3
