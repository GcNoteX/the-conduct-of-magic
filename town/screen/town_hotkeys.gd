class_name TownHotkeys
extends Node

## The keys of the town that aren't about the map itself. Like TownCursor it only says what the
## player wants; TownScreen does it.

## Close whatever is on top
signal wants_back
## Use the person, place or stall the player is standing at
signal wants_to_use
signal wants_bag
signal wants_quests
signal wants_list
## Turn hurrying on or off for good
signal wants_hurry
## For trying the layouts side by side: the next one, or the one before with a `step` of -1
signal wants_layout(step: int)

const BACK_ACTION := &"ui_cancel"
const HURRY_KEY := KEY_SHIFT
const USE_KEYS: Array[Key] = [KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]
const LAYOUT_KEY := KEY_F2

var _cursor: TownCursor
var _keys: Dictionary[Key, Signal] = {}


func _init(cursor: TownCursor) -> void:
	_cursor = cursor
	_keys = {KEY_B: wants_bag, KEY_J: wants_quests, KEY_L: wants_list, KEY_H: wants_hurry}
	for key in USE_KEYS:
		_keys[key] = wants_to_use


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	if key.is_action(BACK_ACTION):
		wants_back.emit()
	elif key.keycode == LAYOUT_KEY:
		wants_layout.emit(-1 if key.shift_pressed else 1)
	elif _cursor.enabled and _keys.has(key.keycode):
		_keys[key.keycode].emit()
	else:
		return
	get_viewport().set_input_as_handled()


## Whether walks are sped up right now
static func is_hurrying() -> bool:
	return Settings.interface.hurries or Input.is_key_pressed(HURRY_KEY)
