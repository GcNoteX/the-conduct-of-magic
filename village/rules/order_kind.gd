@tool
class_name OrderKind
extends Resource

## One sort of order that turns up at the shop: who brings it, what for, and what they say. The
## people, the items and the enchantments are picked from the village when the day starts.

enum Group { VILLAGER, GARRISON }

@export var id: StringName = &""
## Who they are, as it says on their paper
@export var group: Group = Group.VILLAGER
## Whether what they bring is a weapon
@export var is_weapon: bool = false
## Whether they want an enchantment made for weapons
@export var is_weapon_enchantment: bool = false
## Whether they look like somebody from the garrison, whatever their paper says
@export var looks_like_garrison: bool = false
## Without an item of their own, the shop has to have one
@export var brings_item: bool = true
## What they say, with {item} and {enchantment} in it
@export var words: PackedStringArray = []
