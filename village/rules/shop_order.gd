@tool
class_name ShopOrder
extends Resource

## One visitor and what they want done, from walking in until they leave

@export var look: VisitorLook
@export var person_name: String = ""
## Who they are, as it says on their paper
@export var group: OrderKind.Group = OrderKind.Group.VILLAGER
@export var goods: GoodsDefinition
@export var shape: EnchantmentShape
@export var price: int = 0
## Without an item of their own, the shop has to have one
@export var brings_item: bool = true
@export var words: String = ""
## How many more seconds they will wait
@export var patience: float = 0.0
## Whether the player said yes and has what they brought
@export var is_taken: bool = false
## How it was enchanted, or null while it still has to be made
@export var design: EnchantingDesign
## What was started on it and put away, or null
@export var draft: EnchantingDraft


func is_finished() -> bool:
	return design != null


func is_from_garrison() -> bool:
	return group == OrderKind.Group.GARRISON


func describe() -> String:
	return "%s with %s" % [goods.display_name, shape.display_name]
