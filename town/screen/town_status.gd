@tool
class_name TownStatus
extends VBoxContainer

## The time, gold and energy. Both the sidebar and the small box shown while it's closed have one.

const BAR_HEIGHT := 36.0
const GOLD_BAR := Color("c98a2b")
const ENERGY_BAR := Color("4f9a63")

var session: TownSession
## The row with the time, so the owner can add a button to it
var top: HBoxContainer

var _time: Label
var _day: Label
var _gold_bar: ProgressBar
var _gold_label: Label
var _energy_bar: ProgressBar
var _energy_label: Label
var _goal := 0


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	top = HBoxContainer.new()
	add_child(top)
	_time = CandlelitStyles.add_label(top, "", CandlelitStyles.TITLE_LABEL)
	_day = CandlelitStyles.add_label(top, "", CandlelitStyles.SOFT_LABEL)
	_day.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gold_bar = _add_bar(GOLD_BAR)
	_gold_label = _add_bar_label(_gold_bar)
	_energy_bar = _add_bar(ENERGY_BAR)
	_energy_label = _add_bar_label(_energy_bar)
	_energy_bar.max_value = TownTravel.FULL_ENERGY


func show_session(new_session: TownSession) -> void:
	session = new_session
	_goal = 0
	for place in session.town.places:
		_goal = maxi(_goal, place.house_price)
	_gold_bar.max_value = _goal
	refresh()


func refresh() -> void:
	_time.text = ""
	pass_time(TownClock.TICK)
	_day.text = "Day %d" % session.day()
	_gold_bar.value = session.run.gold
	var gold := CandlelitStyles.number(session.run.gold)
	if session.has_house():
		_gold_label.text = "%s gold" % gold
	else:
		_gold_label.text = "%s of %s gold" % [gold, CandlelitStyles.number(_goal)]


## For while time runs: the numbers only change when the clock moves, `tick` minutes at a time
func pass_time(tick: float) -> void:
	_energy_bar.value = session.run.energy
	var time := TownClock.clock_text(session.run.minutes, tick)
	if time != _time.text:
		_time.text = time
		_day.text = "Day %d" % session.day()
		_energy_label.text = "%d energy" % session.run.energy


func _add_bar(colour: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = BAR_HEIGHT
	bar.step = 0.1
	for part: Array in [["fill", colour], ["background", CandlelitStyles.DUSK]]:
		var box := StyleBoxFlat.new()
		box.bg_color = part[1]
		box.set_corner_radius_all(10)
		bar.add_theme_stylebox_override(part[0], box)
	add_child(bar)
	return bar


func _add_bar_label(bar: ProgressBar) -> Label:
	var label := CandlelitStyles.add_label(bar, "")
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label
