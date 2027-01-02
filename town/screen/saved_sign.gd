class_name SavedSign
extends PanelContainer

## A quiet word in the corner when the game has saved by itself. If it couldn't, it says so and
## stays until it can again.

const SAVED := "Saved"
const SECONDS := 1.6
const FADE := 0.8
const FAINT := 0.75

var _text: Label
var _fading: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text = CandlelitStyles.add_label(self, "", CandlelitStyles.SOFT_LABEL)
	modulate.a = 0.0


func tell(problem: String) -> void:
	if _fading != null:
		_fading.kill()
	_text.text = SAVED if problem.is_empty() else problem
	reset_size()
	modulate.a = FAINT if problem.is_empty() else 1.0
	if problem.is_empty():
		_fading = create_tween()
		_fading.tween_interval(SECONDS)
		_fading.tween_property(self, "modulate:a", 0.0, FADE)
