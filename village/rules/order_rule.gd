@tool
@abstract class_name OrderRule
extends Resource

## Something the shop isn't allowed to do. The player checks what everybody asks for against the
## rules, and hears about a mistake when the shop closes. The player reads them in the rulebook (see
## VillageDefinition.rulebook_pages).

## What the player can hold next to each other to see whether it is allowed
enum Fact { GROUP, ITEM, ENCHANTMENT, RULE }

## What breaking it costs
@export var fine: int = 20
## The page of the rulebook it is on, counted from 0
@export var page: int = 0
## What the player finds when two things show that it is broken
@export var finding: String = ""

@abstract func is_broken_by(order: ShopOrder) -> bool

## Whether these two things together show that it is broken
@abstract func is_shown_broken_by(order: ShopOrder, one: Fact, other: Fact) -> bool
