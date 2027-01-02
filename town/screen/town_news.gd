class_name TownNews
extends Control

## Where the game says things in passing: a line of news, and the sign that it saved. It keeps
## both clear of everything that can be clicked, whatever is open and however large the text is.

const GAP := 14.0

var saved_sign := SavedSign.new()

var _toast := TownToast.new()
var _is_at_top := false


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	add_child(saved_sign)
	add_child(_toast)
	_place()


func tell(text: String) -> void:
	_toast.tell(text)
	_place()


## Takes the news away, as it is about something else
func hush() -> void:
	_toast.hush()


## Takes the room around it that is in use: left, top, right and bottom. With a panel in the
## middle the news goes above it, as the buttons of a panel are at its bottom.
func lay_out(used: Vector4, is_at_top: bool) -> void:
	offset_left = used.x
	offset_top = used.y
	offset_right = -used.z
	offset_bottom = -used.w
	if is_at_top != _is_at_top:
		_is_at_top = is_at_top
		_place()


func _place() -> void:
	var direction := Control.GROW_DIRECTION_END if _is_at_top else Control.GROW_DIRECTION_BEGIN
	saved_sign.set_anchors_and_offsets_preset(
		Control.PRESET_TOP_LEFT if _is_at_top else Control.PRESET_BOTTOM_LEFT,
		Control.PRESET_MODE_MINSIZE,
		int(GAP)
	)
	saved_sign.grow_vertical = direction
	_toast.set_anchors_and_offsets_preset(
		Control.PRESET_CENTER_TOP if _is_at_top else Control.PRESET_CENTER_BOTTOM,
		Control.PRESET_MODE_MINSIZE,
		int(GAP)
	)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.grow_vertical = direction
