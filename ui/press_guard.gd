class_name PressGuard
extends RefCounted

## Keeps the second half of a double click from pressing a button that has only just appeared
## under the mouse, such as "Wait for somebody else" where "I don't have that" was

const SECONDS := 0.3


## The same action, except that it does nothing for a moment from now
static func wrap(action: Callable) -> Callable:
	var made_at := Time.get_ticks_msec()
	return func() -> void:
		if Time.get_ticks_msec() - made_at >= SECONDS * 1000.0:
			action.call()
