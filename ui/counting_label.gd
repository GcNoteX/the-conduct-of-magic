class_name CountingLabel
extends Label

## A number that counts up or down to its new value instead of jumping

const SECONDS := 0.5

## Text around the number, such as "%s gold"
var pattern := "%s":
	set(value):
		pattern = value
		_write()

var _shown := 0.0
var _goal := 0
var _counting: Tween


## Goes straight to a number, such as when a run starts
func set_number(value: int) -> void:
	if _counting != null:
		_counting.kill()
	_goal = value
	_show(value)


func count_to(value: int) -> void:
	if value == _goal:
		return
	if not Settings.interface.eases_panels or not is_visible_in_tree():
		set_number(value)
		return
	_goal = value
	if _counting != null:
		_counting.kill()
	_counting = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_counting.tween_method(_show, _shown, float(value), SECONDS)


func shown_number() -> int:
	return roundi(_shown)


func _show(value: float) -> void:
	_shown = value
	_write()


func _write() -> void:
	var words := pattern % CandlelitStyles.number(roundi(_shown))
	if words != text:
		text = words
