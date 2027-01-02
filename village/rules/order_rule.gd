@tool
@abstract class_name OrderRule
extends Resource

## Something the shop isn't allowed to do. The player checks each order against the rules, and
## hears about a mistake when the shop closes.

## The rule as it is written on the board in the shop
@export_multiline var text: String = ""
## What breaking it costs
@export var fine: int = 20

@abstract func is_broken_by(order: ShopOrder) -> bool
