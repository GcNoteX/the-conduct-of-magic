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
var _gold_label: CountingLabel
var _energy_bar: ProgressBar
var _energy_label: Label
var _goal := 0
var _filling: Tween


func _ready() -> void:
	add_theme_constant_override("separation", 10)
	top = HBoxContainer.new()
	add_child(top)
	_time = CandlelitStyles.add_label(top, "", CandlelitStyles.TITLE_LABEL)
	_time.theme_changed.connect(_keep_time_steady)
	_keep_time_steady()
	_day = CandlelitStyles.add_label(top, "", CandlelitStyles.SOFT_LABEL)
	_day.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gold_bar = _add_bar(GOLD_BAR)
	_gold_label = CountingLabel.new()
	_add_bar_label(_gold_bar, _gold_label)
	_energy_bar = _add_bar(ENERGY_BAR)
	_energy_label = Label.new()
	_add_bar_label(_energy_bar, _energy_label)
	_energy_bar.max_value = TownTravel.FULL_ENERGY


func show_session(new_session: TownSession) -> void:
	session = new_session
	_goal = session.town.house_price()
	_gold_bar.max_value = _goal
	_gold_label.set_number(session.run.gold)
	_gold_bar.value = session.run.gold
	refresh()


func refresh() -> void:
	_time.text = ""
	pass_time(TownClock.TICK)
	_day.text = "Day %d" % session.day()
	_fill_gold()
	_gold_label.count_to(session.run.gold)
	_gold_label.pattern = (
		"%s gold" if session.has_house() else "%%s of %s gold" % CandlelitStyles.number(_goal)
	)


## A rounded bar without a percentage on it
static func create_bar(colour: Color, empty: Color = CandlelitStyles.DUSK) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = BAR_HEIGHT
	bar.step = 0.1
	for part: Array in [["fill", colour], ["background", empty]]:
		var box := StyleBoxFlat.new()
		box.bg_color = part[1]
		box.set_corner_radius_all(10)
		bar.add_theme_stylebox_override(part[0], box)
	return bar


## For while time runs: the numbers only change when the clock moves, `tick` minutes at a time
func pass_time(tick: float) -> void:
	_energy_bar.value = session.run.energy
	var time := TownClock.clock_text(session.run.minutes, tick)
	if time != _time.text:
		_time.text = time
		_day.text = "Day %d" % session.day()
		_energy_label.text = "%d energy" % session.run.energy


func _add_bar(colour: Color) -> ProgressBar:
	var bar := create_bar(colour)
	add_child(bar)
	return bar


func _add_bar_label(bar: ProgressBar, label: Label) -> void:
	bar.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	fit_bar(bar, label)


## Makes a bar as tall as the text on it, also after the text size changes
static func fit_bar(bar: ProgressBar, label: Label) -> void:
	var fit := func() -> void:
		bar.custom_minimum_size.y = maxf(BAR_HEIGHT, label.get_combined_minimum_size().y)
	label.minimum_size_changed.connect(fit)
	fit.call()


func _fill_gold() -> void:
	if _filling != null:
		_filling.kill()
	if not Settings.interface.eases_panels or not is_visible_in_tree():
		_gold_bar.value = session.run.gold
		return
	if is_equal_approx(_gold_bar.value, session.run.gold):
		return
	_filling = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_filling.tween_property(_gold_bar, ^"value", session.run.gold, CountingLabel.SECONDS)


## Gives the time the room of the widest one, so the day beside it stays where it is
func _keep_time_steady() -> void:
	_time.custom_minimum_size.x = TownClock.widest_text(
		_time.get_theme_font("font"), _time.get_theme_font_size("font_size")
	)
