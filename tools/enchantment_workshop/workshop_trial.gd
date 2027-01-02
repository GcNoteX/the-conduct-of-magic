@tool
class_name WorkshopTrial
extends Resource

## One go at the real enchanting screen with drafts from the workshop: which item, which reagents
## and which enchantments. It is passed along as a file when the game runs on its own.

const FILE := "user://enchantment_workshop_trial.tres"

@export var title: String = ""
@export var essence: EssenceDefinition
@export var reagents: Array[ReagentDefinition] = []
@export var shapes: Array[EnchantmentShape] = []
