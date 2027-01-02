@tool
class_name StallScreen
extends Control

## The player's stall, seen from behind the table: who has come by, the light, the time and the
## way out. What is said and offered is shown by a StallView, and the player picks which one. The
## rules are in StallSession.

signal packed_up

## Game minutes that pass each second while waiting for somebody
const WAITING_SPEED := 14.0
const STATUS_WIDTH := 340.0
const MARGIN := 36.0
const ARRIVE_SECONDS := 0.45
const ARRIVE_FROM := Vector2(-90, 0)
const NIGHT_COLOUR := Color(0.13, 0.11, 0.36, 0.55)
## Somebody shaking off something they didn't want
const SHAKE := 16.0
const SHAKE_SECONDS := 0.07

@export var table: Texture2D

var stall: StallSession
## Every layout, in the order of InterfacePreferences.Stall
var views: Array[StallView] = []

var _backdrop: TextureRect
var _night: ColorRect
var _figure: TextureRect
var _status: TownStatus
var _leave_button: Button
var _shown_visitor: VisitorNeed
var _tries_left := 0
var _moving: Tween
var _layout := InterfacePreferences.Stall.CARD
## Where the words of the layout shown now are
var _words: VBoxContainer:
	get:
		return view().words


func _ready() -> void:
	theme = CandlelitStyles.THEME
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_backdrop = _add_painting()
	_night = ColorRect.new()
	_night.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_night.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_night)
	_figure = CandlelitStyles.add_picture(self, null, Vector2.ZERO)
	_figure.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_figure.offset_transform_enabled = true
	_add_painting().texture = table
	views = [CardStallView.new(), BubbleStallView.new(), ShelfStallView.new()]
	for new_view in views:
		new_view.hide()
		add_child(new_view)
	var corner := PanelContainer.new()
	corner.custom_minimum_size.x = STATUS_WIDTH
	corner.position = Vector2(MARGIN, MARGIN)
	add_child(corner)
	_status = TownStatus.new()
	corner.add_child(_status)
	_leave_button = CandlelitStyles.add_button(
		self, "Pack up", packed_up.emit, CandlelitStyles.LEAVE_BUTTON
	)
	_leave_button.custom_minimum_size = Vector2(190, 60)
	_leave_button.set_anchors_and_offsets_preset(
		Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, int(MARGIN)
	)
	_leave_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	resized.connect(_lay_out)
	Settings.changed.connect(_lay_out)
	show_layout(Settings.interface.stall)


func open(session: TownSession, spot: StallSpot) -> void:
	stall = StallSession.new(session, spot)
	stall.changed.connect(_refresh)
	for each in views:
		each.stall = stall
	_backdrop.texture = spot.backdrop
	_status.show_session(session)
	# Whoever stood here the last time is gone
	_shown_visitor = null
	_figure.hide()
	_refresh()


func view() -> StallView:
	return views[_layout]


## Switches to another layout at once. The visitor stays and nothing is lost.
func show_layout(new_layout: InterfacePreferences.Stall) -> void:
	view().hide()
	_layout = new_layout
	view().show()
	_lay_out()
	if stall != null:
		view().refresh()


func _lay_out() -> void:
	StallView.place(_figure, view().figure_area())
	_leave_button.offset_right = -MARGIN - view().right_margin()
	_leave_button.offset_left = (
		_leave_button.offset_right - _leave_button.get_combined_minimum_size().x
	)


func _process(delta: float) -> void:
	if visible and stall != null and stall.phase == StallSession.Phase.WAITING:
		stall.pass_time(delta * WAITING_SPEED)
		_status.pass_time(TownClock.TICK)
		_show_light()


func _refresh() -> void:
	_status.refresh()
	_show_light()
	_show_visitor()
	view().refresh()


func _show_light() -> void:
	_night.color = NIGHT_COLOUR
	_night.color.a *= TownClock.darkness(stall.session.run.minutes)


func _show_visitor() -> void:
	if stall.visitor == _shown_visitor:
		if stall.visitor != null and stall.tries_left < _tries_left and stall.price_paid == 0:
			_shake()
		_tries_left = stall.tries_left
		return
	_shown_visitor = stall.visitor
	_tries_left = stall.tries_left
	_figure.visible = stall.visitor != null
	if stall.visitor == null:
		return
	_figure.texture = stall.visitor.person.figure
	_start_moving()
	_figure.offset_transform_position = ARRIVE_FROM
	_figure.modulate.a = 0.0
	_moving.set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_moving.tween_property(_figure, ^"offset_transform_position", Vector2.ZERO, ARRIVE_SECONDS)
	_moving.tween_property(_figure, ^"modulate:a", 1.0, ARRIVE_SECONDS)


func _shake() -> void:
	if not Settings.interface.eases_panels:
		return
	_start_moving()
	_figure.modulate.a = 1.0
	_moving.set_trans(Tween.TRANS_SINE)
	for x: float in [-SHAKE, SHAKE, -SHAKE / 2.0, 0.0]:
		_moving.tween_property(
			_figure, ^"offset_transform_position", Vector2(x, 0.0), SHAKE_SECONDS
		)


func _start_moving() -> void:
	if _moving != null:
		_moving.kill()
	_moving = create_tween()


func _add_painting() -> TextureRect:
	var out := CandlelitStyles.add_picture(self, null, Vector2.ZERO)
	out.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	out.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return out
