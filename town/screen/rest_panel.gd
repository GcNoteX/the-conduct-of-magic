class_name RestPanel
extends PanelContainer

## Choosing how long to rest, and waking up early. It works the same in a bed and outdoors,
## only slower outdoors.

signal closed

const STEP_HOURS := 0.5
## Enough to sleep from one morning to the next
const MOST_HOURS := 24.0
## Game minutes that pass each second while asleep
const SLEEP_SPEED := 100.0
## Time flies while asleep, so the clock moves a whole hour at a time
const TICK := 60.0

var session: TownSession

var _left := 0.0
var _fell_asleep_at := 0
var _asleep := false
var _title: Label
var _note: Label
var _slider: HSlider
var _outcome: Label
var _quick: HBoxContainer
var _rest_button: Button
var _leave_button: Button


func _ready() -> void:
	theme_type_variation = CandlelitStyles.PARCHMENT_PANEL
	custom_minimum_size.x = 720
	mouse_force_pass_scroll_events = false
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	add_child(box)
	_title = CandlelitStyles.add_label(box, "", CandlelitStyles.INK_HEADING_LABEL)
	_note = CandlelitStyles.add_text(box, "", CandlelitStyles.INK_LABEL)
	_quick = HBoxContainer.new()
	box.add_child(_quick)
	_add_quick("Until rested", func() -> float: return session.travel.minutes_to_full(_in_bed()))
	_add_quick(
		"Until morning",
		func() -> float: return TownClock.next_morning(session.run.minutes) - session.run.minutes
	)
	_slider = HSlider.new()
	_slider.min_value = STEP_HOURS
	_slider.max_value = MOST_HOURS
	_slider.step = STEP_HOURS
	_slider.custom_minimum_size.y = 40
	_slider.focus_mode = Control.FOCUS_NONE
	_slider.value_changed.connect(func(_value: float) -> void: _refresh())
	_style_slider()
	box.add_child(_slider)
	_outcome = CandlelitStyles.add_text(box, "", CandlelitStyles.INK_LABEL)
	_rest_button = CandlelitStyles.add_button(box, "", _toggle, CandlelitStyles.GOLD_BUTTON)
	_rest_button.custom_minimum_size.y = 60
	_leave_button = CandlelitStyles.add_button(
		box, "Don’t rest", close, CandlelitStyles.LEAVE_BUTTON
	)


func open(new_session: TownSession) -> void:
	session = new_session
	_asleep = false
	_title.text = "Sleep at the inn" if _in_bed() else "Rest here"
	if session.run.energy < 1.0:
		_note.text = "You’re too tired to walk any further."
	elif _in_bed():
		_note.text = "A bed gives your energy back the fastest."
	else:
		_note.text = "You can rest anywhere, but it takes twice as long as in a bed."
	_slider.value = (
		ceilf(session.travel.minutes_to_full(_in_bed()) / TownClock.HOUR / STEP_HOURS) * 0.5
	)
	_refresh()


func is_asleep() -> bool:
	return _asleep


## Wakes up if asleep, and goes back to the map
func close() -> void:
	_asleep = false
	closed.emit()


func _process(delta: float) -> void:
	if not _asleep:
		return
	var step := minf(delta * SLEEP_SPEED, _left)
	_left -= step
	session.travel.rest(step, session.has_bed_here())
	if _left <= 0.0:
		close()
	else:
		_refresh()


func _toggle() -> void:
	if _asleep:
		# The second half of a double click doesn't count as waking up again
		if Time.get_ticks_msec() - _fell_asleep_at >= PressGuard.SECONDS * 1000.0:
			close()
	else:
		_asleep = true
		_fell_asleep_at = Time.get_ticks_msec()
		_left = _slider.value * TownClock.HOUR
		_refresh()


func _in_bed() -> bool:
	return session.has_bed_here()


func _refresh() -> void:
	# Nothing is hidden while asleep, so the sheet stays as it is under the mouse
	for button: Button in _quick.get_children():
		button.disabled = _asleep
	_slider.editable = not _asleep
	_leave_button.disabled = _asleep
	if _asleep:
		_rest_button.text = "Wake up now"
		_slider.set_value_no_signal(_left / TownClock.HOUR)
		var time := TownClock.clock_text(session.run.minutes, TICK)
		if not _outcome.text.contains(" %s," % time):
			_outcome.text = "Asleep. It’s %s, and you have %d energy." % [time, session.run.energy]
		return
	var minutes := _slider.value * TownClock.HOUR
	_rest_button.text = "Rest for %s" % TownClock.span_text(minutes)
	_outcome.text = (
		"You’ll wake at %s with %d energy. You have %d now."
		% [
			TownClock.clock_text(session.run.minutes + minutes),
			session.travel.energy_after_rest(minutes, _in_bed()),
			session.run.energy
		]
	)


## The theme's own slider is too pale to see on parchment
func _style_slider() -> void:
	for part: Array in [
		["slider", CandlelitStyles.INK],
		["grabber_area", CandlelitStyles.GOLD],
		["grabber_area_highlight", CandlelitStyles.GOLD]
	]:
		var bar := StyleBoxFlat.new()
		bar.bg_color = part[1]
		bar.set_corner_radius_all(7)
		bar.content_margin_top = 7
		bar.content_margin_bottom = 7
		_slider.add_theme_stylebox_override(part[0], bar)


func _add_quick(text: String, minutes: Callable) -> void:
	var button := CandlelitStyles.add_button(
		_quick,
		text,
		func() -> void:
			_slider.value = ceilf(minutes.call() / TownClock.HOUR / STEP_HOURS) * STEP_HOURS,
		CandlelitStyles.INK_BUTTON
	)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
