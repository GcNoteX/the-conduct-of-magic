class_name WeaveResolution
extends Resource
## One grid fineness a player can weave an item at: how many cells run along the item's longest
## side, and how many magic nodes it adds to the item's cap.

@export var display_name: String = ""
## Hex cells along the silhouette's longest side
@export_range(4.0, 30.0, 0.5) var cells_along: float = 8.0
## Magic nodes this resolution adds to the item's node cap
@export_range(0, 6) var extra_nodes: int = 0
