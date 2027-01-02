class_name TownToast
extends PanelContainer

## A line of news over the map that goes away by itself

const SECONDS := 4.0
const FADE := 0.5
## Kept free beside the text before it goes over two lines
const SIDE_ROOM := 90.0

var _text: Label
var _fading: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text = CandlelitStyles.add_text(self, "")
	_text.clip_text = true
	_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hide()


func tell(text: String) -> void:
	_text.text = text
	var width := minf(
		CandlelitStyles.text_width(_text, text) + 2.0, get_parent_area_size().x - SIDE_ROOM
	)
	# A label that wraps only finds its height after it has its width, so it's measured here
	_text.custom_minimum_size = Vector2(width, CandlelitStyles.text_height(_text, text, width))
	modulate.a = 1.0
	show()
	if _fading != null:
		_fading.kill()
	_fading = create_tween()
	_fading.tween_interval(SECONDS)
	_fading.tween_property(self, "modulate:a", 0.0, FADE)
	_fading.tween_callback(hide)


## Takes the news away at once
func hush() -> void:
	if _fading != null:
		_fading.kill()
	hide()
