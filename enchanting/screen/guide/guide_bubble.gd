class_name GuideBubble
extends Control

## Teaches by pointing: a slip of paper beside the real thing, which moves on once the player has
## done what it says. It never gets in the way of the mouse, except for its own buttons.

## It was skipped, or the last step was done
signal finished

const WIDTH := 430.0
const GAP := 26.0
const EDGE := 12.0
const PULSE_SECONDS := 1.4
const FRAME := 4.0
## The dark edge on each side of it
const SHADE := 3.0
## How many places are tried across and down the screen
const PLACES := 16
## What covering the target costs against covering something else, and being further off
const COVERS_TARGET := 20.0
const PER_PIXEL_AWAY := 9.0

## Gives the things the slip shouldn't cover, as an array of Rect2
var keep_clear := Callable()

var _steps: Array[GuideStep] = []
var _index := 0
## Shown again on request, so steps already done wait for "Next" instead of being skipped
var _is_replay := false
var _waits := false
var _time := 0.0
var _target := Rect2()
## The target and the slip's size when its place was last worked out
var _placed_for := Rect2()
var _slip: PanelContainer
var _count: Label
var _words: Label
var _next: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slip = PanelContainer.new()
	_slip.theme_type_variation = CandlelitStyles.PARCHMENT_PANEL
	_slip.custom_minimum_size.x = WIDTH
	_slip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_slip)
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_slip.add_child(box)
	_words = CandlelitStyles.add_text(box, "", CandlelitStyles.INK_LABEL)
	_words.custom_minimum_size.x = WIDTH - 60.0
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row)
	_count = CandlelitStyles.add_label(row, "", CandlelitStyles.INK_SOFT_LABEL)
	_count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_next = CandlelitStyles.add_button(row, "Next", _go_on, CandlelitStyles.INK_BUTTON)
	CandlelitStyles.add_button(row, "Skip this", finish, CandlelitStyles.INK_BUTTON)
	hide()


func start(steps: Array[GuideStep], is_replay: bool) -> void:
	_steps = steps
	_is_replay = is_replay
	_time = 0.0
	show()
	_go_to(0)


func is_running() -> bool:
	return visible


func step() -> int:
	return _index


func finish() -> void:
	if visible:
		hide()
		finished.emit()


## Puts it away without counting it as seen
func stop() -> void:
	hide()


func _process(delta: float) -> void:
	if not visible or _steps.is_empty():
		return
	_time += delta
	var current := _steps[_index]
	if not _waits and bool(current.is_done.call()):
		_go_on()
		if not visible:
			return
		current = _steps[_index]
	elif not _is_replay:
		_go_back_if_undone()
		current = _steps[_index]
	_words.text = current.text.call()
	_count.text = "%d of %d" % [_index + 1, _steps.size()]
	_target = current.where.call()
	_target.position -= global_position
	_slip.reset_size()
	var placed_for := Rect2(_target.position, _target.size + _slip.size)
	if not placed_for.is_equal_approx(_placed_for):
		_placed_for = placed_for
		_slip.position = _place_for(_slip.size)
	queue_redraw()


func _draw() -> void:
	if _target.size == Vector2.ZERO:
		return
	var swing := 0.5 + 0.5 * sin(_time * TAU / PULSE_SECONDS)
	if EnchantingOptions.less_motion():
		swing = 0.5
	var frame := StyleBoxFlat.new()
	frame.draw_center = false
	frame.set_corner_radius_all(14)
	# Dark on either side of the gold, so it shows on parchment as well as at night
	var around := _target.grow(6.0 + 5.0 * swing)
	frame.set_border_width_all(roundi(FRAME + SHADE * 2.0))
	frame.border_color = CandlelitStyles.INK
	draw_style_box(frame, around.grow(SHADE))
	frame.set_border_width_all(roundi(FRAME))
	frame.border_color = CandlelitStyles.GOLD.lerp(CandlelitStyles.BRIGHT_GOLD, swing)
	draw_style_box(frame, around)
	var slip := Rect2(_slip.position, _slip.size)
	var from := _nearest_in(slip, _target.get_center())
	var to := _nearest_in(_target.grow(6.0), from)
	if from.distance_to(to) > 4.0:
		draw_line(from, to, CandlelitStyles.INK, FRAME + SHADE * 2.0, true)
		draw_circle(to, 7.0 + SHADE, CandlelitStyles.INK, true, -1.0, true)
		draw_line(from, to, CandlelitStyles.BRIGHT_GOLD, FRAME, true)
		draw_circle(to, 7.0, CandlelitStyles.BRIGHT_GOLD, true, -1.0, true)


func _go_to(index: int) -> void:
	_index = index
	_placed_for = Rect2()
	_waits = _is_replay and bool(_steps[index].is_done.call())
	_next.visible = _waits


func _go_on() -> void:
	if _index + 1 >= _steps.size():
		finish()
	else:
		_go_to(_index + 1)


## Something a later step needs was taken away again, such as the only reagent
func _go_back_if_undone() -> void:
	for i in _index:
		if not bool(_steps[i].is_done.call()):
			_go_to(i)
			return


## The place nearest the target that covers the fewest things the player needs to see
func _place_for(slip: Vector2) -> Vector2:
	var clear: Array[Rect2] = []
	for rect: Rect2 in keep_clear.call():
		clear.append(Rect2(rect.position - global_position, rect.size))
	var first := Vector2.ONE * EDGE
	var room := size - slip - first * 2.0
	var best := first
	var least := INF
	for column in PLACES + 1:
		for row in PLACES + 1:
			var at := first + room * Vector2(column, row) / PLACES
			var rect := Rect2(at, slip)
			var cost := rect.intersection(_target.grow(GAP)).get_area() * COVERS_TARGET
			for thing in clear:
				cost += rect.intersection(thing).get_area()
			var middle := _target.get_center()
			cost += _nearest_in(rect, middle).distance_to(middle) * PER_PIXEL_AWAY
			if cost < least:
				least = cost
				best = at
	return best


static func _nearest_in(rect: Rect2, point: Vector2) -> Vector2:
	return point.clamp(rect.position, rect.end)
