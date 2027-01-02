@tool
class_name VillageDefinition
extends Resource

## Everything about the village: who comes to the shop and what for, the rules in the book, the
## places that open later, and what the player starts with

@export_group("The shop")
@export var days: Array[VillageDayPlan] = []
@export var rules: Array[OrderRule] = []
## The pages of the rulebook, each with its heading on the first line
@export var rulebook_pages: PackedStringArray = []
## Where people can walk in the shop
@export var shop_ground: MapTerrain
## How many people can be in the shop together
@export_range(1, 8) var most_inside: int = 4
## How long somebody waits before they leave. It stands still while the player talks or enchants.
@export_range(10.0, 600.0) var patience_seconds: float = 120.0
@export_range(1.0, 60.0) var seconds_between_visitors: float = 9.0
## What people bring, or ask the shop for
@export var items: Array[GoodsDefinition] = []
## The enchantments people ask for on weapons
@export var weapon_enchantments: Array[EnchantmentShape] = []
## The ones they ask for on everything else
@export var other_enchantments: Array[EnchantmentShape] = []
## Enchantments that can only go on items made of one thing
@export var needs_essence: Dictionary[EnchantmentShape, EssenceDefinition] = {}
## What the work is worth, by enchantment. The item's worth is added to it.
@export var fees: Dictionary[EnchantmentShape, int] = {}
@export_group("Visitors")
@export var villager_bodies: Array[PersonPart] = []
@export var villager_heads: Array[PersonPart] = []
@export var garrison_bodies: Array[PersonPart] = []
@export var garrison_heads: Array[PersonPart] = []
@export var names: PackedStringArray = []
@export_group("What visitors say")
@export var taken_words: PackedStringArray = []
@export var refused_words: PackedStringArray = []
@export var thanks_words: PackedStringArray = []
@export var impatient_words: PackedStringArray = []
@export var gave_up_words: PackedStringArray = []
@export_group("The village")
## Where the player can walk on the map, and how fast
@export var ground: MapTerrain
@export var places: Array[VillagePlace] = []
@export_group("The start")
@export var player_look: VisitorLook
@export var start_gold: int = 20
@export var start_shapes: Array[EnchantmentShape] = []
## What is in the jars on the first day, by the reagent
@export var start_reagents: Dictionary[ReagentDefinition, int] = {}

@export_group("Running out")
## What the uncle leaves in the jars overnight for a player who can't go on
@export var handout: Dictionary[ReagentDefinition, int] = {}
## With less gold than this, and fewer reagents in all than in the handout, the player gets it
@export var handout_below: int = 12


func can_go_on(shape: EnchantmentShape, goods: GoodsDefinition) -> bool:
	return not needs_essence.has(shape) or needs_essence[shape] == goods.essence


## What two things next to each other show that isn't allowed, or nothing. With a page of the
## rulebook it has to be a rule on that page.
func find_contradiction(
	order: ShopOrder, one: OrderRule.Fact, other: OrderRule.Fact, page: int = -1
) -> String:
	for rule in rules:
		if (page < 0 or page == rule.page) and rule.is_shown_broken_by(order, one, other):
			return rule.finding
	return ""


func plan_for(day: int) -> VillageDayPlan:
	return days[mini(day, days.size()) - 1]
