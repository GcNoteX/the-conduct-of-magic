class_name GuideStep
extends RefCounted

## One step of a guide: a sentence, the thing on the screen it is about, and when it's done

var text: Callable
## Gives the Rect2 on the screen to point at
var where: Callable
var is_done: Callable


func _init(new_text: Callable, new_where: Callable, new_is_done: Callable) -> void:
	text = new_text
	where = new_where
	is_done = new_is_done
