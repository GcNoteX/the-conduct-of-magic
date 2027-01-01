class_name BarView
extends HudView

## A slim bar along the top edge with the numbers on the left and, on the right, buttons that pop
## out a drawer with the bag or the quests. The map keeps its full width.

const DRAWER_WIDTH := 540.0
const QUESTS_HEIGHT := 560.0
const GAP := 14.0
const ENERGY_WIDTH := 190.0
const ICON_SIZE := Vector2(44, 44)
const PURSE := preload("res://town/art/hud/purse.svg")
const EDGE_COLOUR := Color("5a4580")

## How far the drawer is out, from 0 to 1
var out := 0.0:
	set(value):
		out = value
		_lay_out()

var _strip: PanelContainer
var _time: Label
var _day: Label
var _gold: CountingLabel
var _goal: Label
var _energy_bar: ProgressBar
var _energy: Label
var _quests_button: Button
var _bag_button: Button
## Cuts off the drawer where it comes out from under the bar
var _window: Control
var _drawer: PanelContainer
var _jobs: JobList
var _quests: VBoxContainer
var _bag: BagSection


func _ready() -> void:
	_build_drawer()
	_build_strip()
	ledger.changed.connect(_bag.refresh)
	_strip.resized.connect(_lay_out)
	_drawer.minimum_size_changed.connect(_lay_out)
	resized.connect(_lay_out)
	Settings.changed.connect(_lay_out)
	_lay_out()


func show_session() -> void:
	_gold.set_number(ledger.session.run.gold)
	refresh()


func refresh() -> void:
	var session := ledger.session
	_time.text = ""
	pass_time(TownClock.TICK)
	_gold.count_to(session.run.gold)
	_goal.visible = not session.has_house()
	_goal.text = "of %s gold" % CandlelitStyles.number(session.town.house_price())
	_quests_button.text = "Quests %d" % ledger.open_jobs()
	_bag_button.text = "Bag %d of %d" % [session.run.bag.used_slots(), TownBag.SLOTS]
	_jobs.refresh()
	_bag.refresh()


func pass_time(tick: float) -> void:
	var run := ledger.session.run
	_energy_bar.value = run.energy
	var time := TownClock.clock_text(run.minutes, tick)
	if time != _time.text:
		_time.text = time
		_day.text = "Day %d" % ledger.session.day()
		_energy.text = "%d energy" % run.energy


func open(new_part: Part) -> void:
	var was := part
	super(new_part)
	_quests_button.set_pressed_no_signal(part == Part.QUESTS)
	_bag_button.set_pressed_no_signal(part == Part.BAG)
	if part != Part.NONE:
		_quests.visible = part == Part.QUESTS
		_bag.visible = part == Part.BAG
		_drawer.reset_size()
		if was != Part.NONE and was != part:
			out = 0.0
	_slide(^"out", part != Part.NONE)


func open_drawer() -> Control:
	return _drawer if part != Part.NONE else null


func map_margins() -> Vector4:
	return Vector4(0.0, _strip.size.y, 0.0, 0.0)


func panel_margins() -> Vector4:
	return Vector4(0.0, _strip.size.y, (_wide(DRAWER_WIDTH) + GAP) * out, 0.0)


func _lay_out() -> void:
	if _strip == null:
		return
	_window.offset_top = _strip.size.y
	_drawer.custom_minimum_size.x = _wide(DRAWER_WIDTH)
	# As tall as what is in it, also when that gets shorter
	_drawer.size = Vector2(_wide(DRAWER_WIDTH), 0.0)
	_drawer.position = Vector2(
		size.x - _wide(DRAWER_WIDTH) - GAP, GAP - (1.0 - out) * (_drawer.size.y + GAP)
	)
	_drawer.visible = out > 0.0 or part != Part.NONE
	moved.emit()


func _build_strip() -> void:
	_strip = PanelContainer.new()
	_strip.mouse_force_pass_scroll_events = false
	var back := StyleBoxFlat.new()
	back.bg_color = CandlelitStyles.DUSK
	back.border_color = EDGE_COLOUR
	back.border_width_bottom = 3
	back.content_margin_left = 24
	back.content_margin_right = 14
	back.content_margin_top = 7
	back.content_margin_bottom = 9
	_strip.add_theme_stylebox_override("panel", back)
	_strip.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	add_child(_strip)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_strip.add_child(row)
	_time = CandlelitStyles.add_label(row, "", CandlelitStyles.HEADING_LABEL)
	_time.theme_changed.connect(_keep_time_steady)
	_keep_time_steady()
	_day = CandlelitStyles.add_label(row, "", CandlelitStyles.SOFT_LABEL)
	_add_gap(row, 18.0)
	CandlelitStyles.add_picture(row, PURSE, ICON_SIZE)
	_gold = CountingLabel.new()
	_gold.theme_type_variation = CandlelitStyles.HEADING_LABEL
	row.add_child(_gold)
	_goal = CandlelitStyles.add_label(row, "", CandlelitStyles.SOFT_LABEL)
	_add_gap(row, 18.0)
	_energy_bar = TownStatus.create_bar(TownStatus.ENERGY_BAR, CandlelitStyles.NIGHT)
	_energy_bar.max_value = TownTravel.FULL_ENERGY
	_energy_bar.custom_minimum_size.x = ENERGY_WIDTH
	_energy_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_energy_bar)
	_energy = CandlelitStyles.add_label(_energy_bar, "")
	_energy.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_energy.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_energy.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	TownStatus.fit_bar(_energy_bar, _energy)
	CandlelitStyles.add_button(
		row, "Rest here", ledger.wants_rest.emit, CandlelitStyles.SMALL_BUTTON
	)
	var space := Control.new()
	space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(space)
	_quests_button = _add_drawer_button(row, Part.QUESTS, "J")
	_bag_button = _add_drawer_button(row, Part.BAG, "B")
	CandlelitStyles.add_button(
		row, "Save and leave", ledger.wants_menu.emit, CandlelitStyles.SMALL_BUTTON
	)


func _add_drawer_button(row: Control, opened: Part, key: String) -> Button:
	var button := CandlelitStyles.add_button(
		row,
		"",
		func() -> void: open(Part.NONE if part == opened else opened),
		CandlelitStyles.SMALL_BUTTON
	)
	button.toggle_mode = true
	button.tooltip_text = key
	return button


func _add_gap(row: Control, width: float) -> void:
	var gap := Control.new()
	gap.custom_minimum_size.x = width
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(gap)


func _build_drawer() -> void:
	_window = Control.new()
	_window.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_window.clip_contents = true
	add_child(_window)
	_drawer = PanelContainer.new()
	_drawer.mouse_force_pass_scroll_events = false
	_window.add_child(_drawer)
	var box := VBoxContainer.new()
	_drawer.add_child(box)
	_quests = VBoxContainer.new()
	_quests.custom_minimum_size.y = QUESTS_HEIGHT
	box.add_child(_quests)
	CandlelitStyles.add_label(_quests, "Quests and requests", CandlelitStyles.HEADING_LABEL)
	_jobs = JobList.new()
	_jobs.ledger = ledger
	_quests.add_child(_jobs)
	_bag = BagSection.new()
	_bag.ledger = ledger
	box.add_child(_bag)


func _keep_time_steady() -> void:
	_time.custom_minimum_size.x = TownClock.widest_text(
		_time.get_theme_font("font"), _time.get_theme_font_size("font_size")
	)
