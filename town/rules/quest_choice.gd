@tool
class_name QuestChoice
extends Resource

## One way to answer a step of a quest: what it takes, and what it changes

## What the button says
@export var label: String = ""
## What has to be handed over, or null for nothing
@export var wanted: WantedGoods
## What the person says afterwards
@export_multiline var thanks: String = ""
## What changed, told plainly
@export_multiline var news: String = ""
## What the player learned about the world, kept with the quest
@export_multiline var lore: String = ""
@export var pay: int = 0
## Marked as done for good. Map pictures, roads, places, goods and visitors can wait for these.
@export var marks: Array[StringName] = []
@export var teaches: EnchantmentShape
