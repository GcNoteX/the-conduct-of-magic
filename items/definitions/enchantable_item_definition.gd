class_name EnchantableItemDefinition
extends ItemDefinition

"""
The immutable aspects of an EnchantableItem, used in a factory
when creating new EnchantableItem's for the game
"""

@export_category("Enchanting")
## A fixed, hand-painted map. Items with a silhouette are woven instead and leave this empty.
@export var map_template: HexMapDefinition

@export_category("Weaving")
## The item's shape: opaque pixels are the item. Weaving builds the map's cells from it, and the
## board draws it under the cells. Empty for items with a fixed map.
@export var silhouette: Texture2D
## The most magic nodes a weave can hold at the coarsest resolution; finer ones add more
@export_range(1, 12) var node_cap: int = 4
## The rune each woven magic node puts on its lines and gives back when freed
@export var weave_rune: RuneSet.Rune = RuneSet.Rune.STONE


## Whether a copy of this item has to be woven before it can be inscribed
func needs_weaving() -> bool:
	return silhouette != null
