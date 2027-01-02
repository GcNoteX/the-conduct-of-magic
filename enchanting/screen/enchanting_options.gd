class_name EnchantingOptions
extends RefCounted

## What the player likes on the enchanting screen. Kept by Settings, so it holds for every item
## and every run and is never part of a save.

## When the board shows where the chosen enchantment would fit
enum Hints { OFF, WHEN_PICKED, ALWAYS }

const HINT_NAMES: Array[String] = ["Never", "When I pick one", "Always"]

const KEY_LAYOUT := "enchanting_layout"
const KEY_HINTS := "enchanting_hints"
const KEY_NODE_NAMES := "enchanting_node_names"
const KEY_LESS_MOTION := "less_motion"
const KEY_GUIDE_SEEN := "enchanting_guide_seen"


static func layout() -> int:
	return int(Settings.get_choice(KEY_LAYOUT, 0))


static func set_layout(index: int) -> void:
	Settings.set_choice(KEY_LAYOUT, index)


static func hints() -> Hints:
	return int(Settings.get_choice(KEY_HINTS, Hints.WHEN_PICKED)) as Hints


static func set_hints(hints_shown: Hints) -> void:
	Settings.set_choice(KEY_HINTS, int(hints_shown))


static func names_nodes() -> bool:
	return bool(Settings.get_choice(KEY_NODE_NAMES, false))


static func set_names_nodes(shown: bool) -> void:
	Settings.set_choice(KEY_NODE_NAMES, shown)


static func less_motion() -> bool:
	return bool(Settings.get_choice(KEY_LESS_MOTION, false))


static func set_less_motion(less: bool) -> void:
	Settings.set_choice(KEY_LESS_MOTION, less)


static func guide_seen() -> bool:
	return bool(Settings.get_choice(KEY_GUIDE_SEEN, false))


static func set_guide_seen(seen: bool) -> void:
	Settings.set_choice(KEY_GUIDE_SEEN, seen)
