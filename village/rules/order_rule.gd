@tool
@abstract class_name OrderRule
extends Resource

## Something the shop isn't allowed to do. The player checks what everybody asks for against the
## rules, and hears about a mistake when the shop closes. The player reads them in the rulebook (see
## VillageDefinition.rulebook_pages).

## What breaking it costs
@export var fine: int = 20

@abstract func is_broken_by(order: ShopOrder) -> bool
