class_name Keepsake
extends Button

## One of the player's things lying on the map, with a paper tag: the notebook, the bag, the purse
## or the candle. It lifts a little under the mouse.

const PICTURE_SIZE := 118.0
const LIFT := Vector2(0, -10)
const LIFT_SECONDS := 0.12

var tag: CountingLabel

var _picture: TextureRect
var _lifting: Tween


func _init(texture: Texture2D, action: Callable) -> void:
	focus_mode = Control.FOCUS_NONE
	flat = true
	custom_minimum_size = Vector2(PICTURE_SIZE + 12.0, 0.0)
	for style: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		add_theme_stylebox_override(style, StyleBoxEmpty.new())
	pressed.connect(action)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", -6)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(box)
	box.minimum_size_changed.connect(
		func() -> void:
			custom_minimum_size = box.get_combined_minimum_size().max(custom_minimum_size)
	)
	_picture = CandlelitStyles.add_picture(box, texture, Vector2.ONE * PICTURE_SIZE)
	_picture.offset_transform_enabled = true
	var slip := PanelContainer.new()
	slip.theme_type_variation = CandlelitStyles.SLIP_PANEL
	slip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(slip)
	tag = CountingLabel.new()
	tag.theme_type_variation = CandlelitStyles.INK_LABEL
	slip.add_child(tag)


func _ready() -> void:
	mouse_entered.connect(_lift.bind(true))
	mouse_exited.connect(_lift.bind(false))


## Draws something on top of the picture, such as the candle
func add_to_picture(part: Control) -> void:
	part.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_picture.add_child(part)


func _lift(is_up: bool) -> void:
	if _lifting != null:
		_lifting.kill()
	var to := LIFT if is_up else Vector2.ZERO
	if not Settings.interface.eases_panels:
		_picture.offset_transform_position = to
		return
	_lifting = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_lifting.tween_property(_picture, ^"offset_transform_position", to, LIFT_SECONDS)
