class_name Curtain
extends ColorRect

## Lifts from the whole screen when something full-size takes its place, such as the stall, so
## it doesn't cut from one picture to the next. It never catches the mouse.

const SECONDS := 0.28
const COLOUR := Color("0b0711")

var _lifting: Tween


func _init() -> void:
	color = COLOUR
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()


func lift() -> void:
	if not Settings.interface.eases_panels:
		return
	if _lifting != null:
		_lifting.kill()
	show()
	modulate.a = 1.0
	_lifting = create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_lifting.tween_property(self, ^"modulate:a", 0.0, SECONDS)
	_lifting.tween_callback(hide)
