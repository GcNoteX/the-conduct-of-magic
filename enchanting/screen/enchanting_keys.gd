class_name EnchantingKeys
extends Node

## The enchanting screen's keys. It only listens while the screen is showing.

const DIGITS := 9

## What each key does
var actions: Dictionary[Key, Callable] = {}
## The same, with Ctrl (or Cmd) held
var ctrl_actions: Dictionary[Key, Callable] = {}
## Called with 1 to 9 and whether Shift is held
var on_digit := Callable()

var _screen: Control


func _init(screen: Control) -> void:
	_screen = screen


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or not _screen.is_visible_in_tree():
		return
	if press(key):
		get_viewport().set_input_as_handled()


## Does what a key stands for. Returns false if it means nothing here.
func press(key: InputEventKey) -> bool:
	if key.is_command_or_control_pressed():
		var code := key.keycode
		if code == KEY_Z and key.shift_pressed:
			code = KEY_Y
		if not ctrl_actions.has(code):
			return false
		ctrl_actions[code].call()
		return true
	var digit := _digit(key)
	if digit > 0 and not key.echo:
		on_digit.call(digit, key.shift_pressed)
		return true
	if not actions.has(key.keycode) or key.echo:
		return false
	actions[key.keycode].call()
	return true


## The number on the key itself, so Shift and other keyboard layouts don't change it
func _digit(key: InputEventKey) -> int:
	for first: Key in [KEY_1, KEY_KP_1]:
		for code: Key in [key.keycode, key.physical_keycode]:
			if code >= first and code < first + DIGITS:
				return code - first + 1
	return 0
