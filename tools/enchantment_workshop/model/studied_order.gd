@tool
class_name StudiedOrder
extends RefCounted

## One row of reagents on one essence, and what can be drawn on what it grows

var essence: EssenceDefinition
var reagents: Array[ReagentDefinition] = []
var nodes: int = 0
## What the reagents cost where they're cheapest, or -1 if one of them isn't sold
var cost: int = 0
## In how many places each enchantment fits. One that isn't here doesn't fit.
var ways: Dictionary[EnchantmentShape, int] = {}
## The enchantments that fit together with the one the study is about
var beside: Dictionary[EnchantmentShape, bool] = {}
## The traits it can come out with if everything is drawn
var traits: Array[TraitRule] = []


func allows(shape: EnchantmentShape) -> bool:
	return ways.has(shape)


func describe() -> String:
	var names: PackedStringArray = []
	for reagent in reagents:
		names.append(reagent.display_name)
	return ", then ".join(names)
