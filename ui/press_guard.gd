@tool
class_name PressGuard
extends RefCounted

## Keeps the second half of a double click from pressing a button that has only just appeared
## under the mouse, such as "Wait for somebody else" where "I don't have that" was

const SECONDS := 0.3


## The same action, except that it does nothing for a moment from now. The moment is over by the
## clock or in game time, whichever comes first, as a game played by a test runs ahead of the clock.
static func wrap(action: Callable) -> Callable:
	var made_at := Time.get_ticks_msec()
	var moment := (Engine.get_main_loop() as SceneTree).create_timer(SECONDS)
	return func() -> void:
		var is_over := Time.get_ticks_msec() - made_at >= SECONDS * 1000.0
		if is_over or moment.time_left <= 0.0:
			action.call()
