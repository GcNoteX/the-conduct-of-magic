class_name KeepsakesView
extends HudView

## Nothing but the player's own things: a notebook, a bag, a purse and a candle lie on the map,
## and the sky shows the time. Clicking the notebook or the bag opens it above them.

const NOTEBOOK := preload("res://town/art/hud/notebook.svg")
const BAG := preload("res://town/art/hud/bag.svg")
const PURSE := preload("res://town/art/hud/purse.svg")
const CANDLESTICK := preload("res://town/art/hud/candlestick.svg")
const MARGIN := 20
const SHEET_WIDTH := 560.0
const PAGE_HEIGHT := 660.0
## How far a sheet rises as it opens
const RISE := 70.0
const COVER := Color("8d2f2b")
const LEATHER := Color("a9682f")
const STITCHES := Color("f0c98a")

## How far the notebook or the bag is open, from 0 to 1
var out := 0.0:
	set(value):
		out = value
		_lay_out()

## The dial with the time under it
var _sky: VBoxContainer
var _dial: SkyDial
var _time: Label
var _things: HBoxContainer
var _notebook: Keepsake
var _bag_thing: Keepsake
var _purse: Keepsake
var _candle: Keepsake
var _flame: CandleGauge
var _page: PanelContainer
var _jobs: JobList
var _pouch: PanelContainer
var _bag: BagSection


func _ready() -> void:
	_build_things()
	_build_sky()
	_build_page()
	_build_pouch()
	ledger.changed.connect(_bag.refresh)
	resized.connect(_lay_out)
	Settings.changed.connect(_lay_out)
	_things.resized.connect(_lay_out)
	_page.minimum_size_changed.connect(_lay_out)
	_pouch.minimum_size_changed.connect(_lay_out)
	_lay_out()


func show_session() -> void:
	_purse.tag.set_number(ledger.session.run.gold)
	refresh()


func refresh() -> void:
	_time.text = ""
	pass_time(TownClock.TICK)
	_notebook.tag.text = "Notes, %d" % ledger.open_jobs()
	var bag := ledger.session.run.bag
	_bag_thing.tag.text = "Bag, %d of %d" % [bag.used_slots(), TownBag.SLOTS]
	_purse.tag.count_to(ledger.session.run.gold)
	_purse.tooltip_text = (
		"The house is yours"
		if ledger.session.has_house()
		else "The house costs %s" % CandlelitStyles.number(ledger.session.town.house_price())
	)
	_jobs.refresh()
	_bag.refresh()


func pass_time(tick: float) -> void:
	var run := ledger.session.run
	_flame.level = run.energy / TownTravel.FULL_ENERGY
	var time := "%s, day %d" % [TownClock.clock_text(run.minutes, tick), ledger.session.day()]
	if time != _time.text:
		_time.text = time
		_dial.minutes = run.minutes
		_candle.tag.text = "%d energy" % run.energy


func open(new_part: Part) -> void:
	var was := part
	super(new_part)
	if part != Part.NONE:
		_page.visible = part == Part.QUESTS
		_pouch.visible = part == Part.BAG
		if was != Part.NONE and was != part:
			out = 0.0
	_slide(^"out", part != Part.NONE)


func open_drawer() -> Control:
	if part == Part.NONE:
		return null
	return _page if part == Part.QUESTS else _pouch


func panel_margins() -> Vector4:
	return Vector4((_wide(SHEET_WIDTH) + MARGIN) * out, 0.0, 0.0, 0.0)


func corner_size() -> Vector2:
	return _sky.size + Vector2.ONE * MARGIN


func whole_map_covers() -> Vector2:
	return Vector2(_things.size.x, _sky.size.x) + Vector2.ONE * MARGIN


func bottom_height() -> float:
	return _things.size.y + MARGIN


func _lay_out() -> void:
	if _pouch == null:
		return
	var bottom := size.y - MARGIN - _things.size.y - 6.0
	for sheet: PanelContainer in [_page, _pouch]:
		if out <= 0.0 and part == Part.NONE:
			sheet.hide()
		var tall := minf(sheet.get_combined_minimum_size().y, bottom - MARGIN)
		sheet.custom_minimum_size.x = _wide(SHEET_WIDTH)
		sheet.size = Vector2(_wide(SHEET_WIDTH), tall)
		sheet.position = Vector2(MARGIN, bottom - sheet.size.y + RISE * (1.0 - out))
		sheet.modulate.a = out
	moved.emit()


func _build_things() -> void:
	_things = HBoxContainer.new()
	_things.add_theme_constant_override("separation", 6)
	_things.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_things.set_anchors_and_offsets_preset(
		Control.PRESET_BOTTOM_LEFT, Control.PRESET_MODE_MINSIZE, MARGIN
	)
	_things.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(_things)
	_notebook = _add_thing(NOTEBOOK, _open_or_close.bind(Part.QUESTS), "J")
	_bag_thing = _add_thing(BAG, _open_or_close.bind(Part.BAG), "B")
	_purse = _add_thing(PURSE, _open_or_close.bind(Part.BAG), "")
	_purse.tag.pattern = "%s gold"
	_candle = _add_thing(CANDLESTICK, ledger.wants_rest.emit, "Rest here")
	_flame = CandleGauge.new()
	_candle.add_to_picture(_flame)


func _add_thing(texture: Texture2D, action: Callable, hint: String) -> Keepsake:
	var thing := Keepsake.new(texture, action)
	thing.tooltip_text = hint
	thing.mouse_force_pass_scroll_events = false
	_things.add_child(thing)
	return thing


func _build_sky() -> void:
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 0)
	box.set_anchors_and_offsets_preset(
		Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, MARGIN
	)
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	add_child(box)
	_sky = box
	_dial = SkyDial.new()
	_dial.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(_dial)
	var slip := PanelContainer.new()
	slip.theme_type_variation = CandlelitStyles.SLIP_PANEL
	slip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slip.custom_minimum_size.x = SkyDial.DIAL_SIZE.x
	box.add_child(slip)
	_time = CandlelitStyles.add_label(slip, "", CandlelitStyles.INK_LABEL)
	_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _build_page() -> void:
	_page = _add_sheet(COVER)
	var paper := PanelContainer.new()
	paper.theme_type_variation = CandlelitStyles.PARCHMENT_PANEL
	paper.custom_minimum_size.y = PAGE_HEIGHT
	_page.add_child(paper)
	var box := VBoxContainer.new()
	paper.add_child(box)
	CandlelitStyles.add_label(box, "Notes", CandlelitStyles.INK_HEADING_LABEL)
	_jobs = JobList.new()
	_jobs.ledger = ledger
	_jobs.is_on_paper = true
	box.add_child(_jobs)
	var row := HBoxContainer.new()
	box.add_child(row)
	CandlelitStyles.add_button(row, "Rest here", ledger.wants_rest.emit, CandlelitStyles.INK_BUTTON)
	CandlelitStyles.add_button(
		row, "Save and leave", ledger.wants_menu.emit, CandlelitStyles.INK_BUTTON
	)
	for button: Button in row.get_children():
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _build_pouch() -> void:
	_pouch = _add_sheet(LEATHER)
	var lining := PanelContainer.new()
	_pouch.add_child(lining)
	_bag = BagSection.new()
	_bag.ledger = ledger
	lining.add_child(_bag)
	_pouch.draw.connect(_draw_stitches.bind(_pouch))


## A sheet with a leather edge, closed until it's opened
func _add_sheet(colour: Color) -> PanelContainer:
	var out_sheet := PanelContainer.new()
	out_sheet.mouse_force_pass_scroll_events = false
	var edge := StyleBoxFlat.new()
	edge.bg_color = colour
	edge.border_color = CandlelitStyles.INK
	edge.set_border_width_all(4)
	edge.set_corner_radius_all(18)
	edge.set_content_margin_all(18)
	edge.shadow_color = MapPainter.SHADOW
	edge.shadow_size = 10
	out_sheet.add_theme_stylebox_override("panel", edge)
	out_sheet.hide()
	add_child(out_sheet)
	return out_sheet


func _draw_stitches(sheet: PanelContainer) -> void:
	var box := Rect2(Vector2.ZERO, sheet.size).grow(-11.0)
	var corners: PackedVector2Array = [
		box.position,
		Vector2(box.end.x, box.position.y),
		box.end,
		Vector2(box.position.x, box.end.y)
	]
	for i in 4:
		sheet.draw_dashed_line(corners[i], corners[(i + 1) % 4], STITCHES, 2.5, 9.0, true, true)


func _open_or_close(wanted: Part) -> void:
	open(Part.NONE if part == wanted else wanted)
