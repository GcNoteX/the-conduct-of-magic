class_name PanelEaser
extends RefCounted

## Slides and fades a panel in and out without ever holding up the player: a panel coming in
## can be clicked at once where it will end up, and one going out no longer catches the mouse.
## Turned off by "Moving panels" in the settings.

const IN_SECONDS := 0.16
const OUT_SECONDS := 0.12
## How far a panel travels, in pixels
const TRAVEL := Vector2(0, 22)
const TWEEN := &"panel_easer_tween"
## How long after something closed the second half of a double click is still meant for it
const SECOND_CLICK_MSEC := 500

static var _left_at := -SECOND_CLICK_MSEC


static func ease_in(panel: Control, from: Vector2 = TRAVEL) -> void:
	_stop(panel)
	var was_hidden := not panel.visible
	panel.show()
	panel.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED
	if not Settings.interface.eases_panels:
		_settle(panel)
		return
	panel.offset_transform_enabled = true
	panel.offset_transform_visual_only = true
	if was_hidden:
		panel.modulate.a = 0.0
		panel.offset_transform_position = from
	var tween := _start(panel)
	tween.tween_property(panel, ^"modulate:a", 1.0, IN_SECONDS)
	tween.tween_property(panel, ^"offset_transform_position", Vector2.ZERO, IN_SECONDS)


static func ease_out(panel: Control, to: Vector2 = TRAVEL / 2.0) -> void:
	_stop(panel)
	if panel.is_visible_in_tree():
		note_leaving()
	if not Settings.interface.eases_panels or not panel.is_visible_in_tree():
		panel.hide()
		_settle(panel)
		return
	panel.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_DISABLED
	panel.offset_transform_enabled = true
	panel.offset_transform_visual_only = true
	var tween := _start(panel)
	tween.tween_property(panel, ^"modulate:a", 0.0, OUT_SECONDS)
	tween.tween_property(panel, ^"offset_transform_position", to, OUT_SECONDS)
	tween.chain().tween_callback(panel.hide)


## For something that closes without sliding out
static func note_leaving() -> void:
	_left_at = Time.get_ticks_msec()


## Whether this is the second half of a double click that has just closed something. It shouldn't
## land on whatever was behind.
static func is_second_click(event: InputEvent) -> bool:
	var button := event as InputEventMouseButton
	return (
		button != null
		and button.double_click
		and button.pressed
		and Time.get_ticks_msec() - _left_at < SECOND_CLICK_MSEC
	)


## Whether a panel is on its way out, or gone
static func is_leaving(panel: Control) -> bool:
	return not panel.visible or panel.mouse_behavior_recursive == Control.MOUSE_BEHAVIOR_DISABLED


static func _start(panel: Control) -> Tween:
	var tween := panel.create_tween().set_parallel()
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	panel.set_meta(TWEEN, tween)
	return tween


static func _stop(panel: Control) -> void:
	if panel.has_meta(TWEEN):
		var tween: Tween = panel.get_meta(TWEEN)
		tween.kill()
		panel.remove_meta(TWEEN)


static func _settle(panel: Control) -> void:
	panel.modulate.a = 1.0
	panel.offset_transform_position = Vector2.ZERO
