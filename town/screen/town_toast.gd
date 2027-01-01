class_name TownToast
extends PanelContainer

## A line of news at the bottom of the map that goes away by itself

const SECONDS := 4.0
const FADE := 0.5

var _text: Label
var _fading: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text = CandlelitStyles.add_label(self, "")
	hide()


func tell(text: String) -> void:
	_text.text = text
	modulate.a = 1.0
	show()
	reset_size()
	if _fading != null:
		_fading.kill()
	_fading = create_tween()
	_fading.tween_interval(SECONDS)
	_fading.tween_property(self, "modulate:a", 0.0, FADE)
	_fading.tween_callback(hide)
