class_name TownSidebar
extends VBoxContainer

## The column beside the map: the time, gold, energy, what the player agreed to do, and the bag

signal wants_rest
signal wants_menu
signal wants_to_enchant(carried: CarriedGoods)
signal wants_to_visit(request: TownRequest)

const BAG_COLUMNS := 4
const TILE := 104.0

var session: TownSession

var _time: Label
var _day: Label
var _gold_bar: ProgressBar
var _gold_label: Label
var _energy_bar: ProgressBar
var _energy_label: Label
var _jobs: VBoxContainer
var _bag_title: Label
var _bag: GridContainer
var _item_row: HBoxContainer
var _news: Label
var _picked: CarriedGoods
var _goal := 0


func _ready() -> void:
	add_theme_constant_override("separation", 12)
	var top := HBoxContainer.new()
	add_child(top)
	_time = CandlelitStyles.add_label(top, "", CandlelitStyles.TITLE_LABEL)
	_day = CandlelitStyles.add_label(top, "", CandlelitStyles.SOFT_LABEL)
	_day.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	CandlelitStyles.add_button(top, "Save and leave", wants_menu.emit)
	var gold := _add_bar(Color("c98a2b"))
	_gold_bar = gold[0]
	_gold_label = gold[1]
	var energy := _add_bar(Color("4f9a63"))
	_energy_bar = energy[0]
	_energy_label = energy[1]
	_energy_bar.max_value = TownTravel.FULL_ENERGY
	CandlelitStyles.add_button(self, "Rest here", wants_rest.emit)
	CandlelitStyles.add_label(self, "You agreed to", CandlelitStyles.HEADING_LABEL)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_jobs = VBoxContainer.new()
	_jobs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_jobs)
	_bag_title = CandlelitStyles.add_label(self, "", CandlelitStyles.HEADING_LABEL)
	_bag = GridContainer.new()
	_bag.columns = BAG_COLUMNS
	add_child(_bag)
	_item_row = HBoxContainer.new()
	_item_row.custom_minimum_size.y = 52
	add_child(_item_row)
	_news = CandlelitStyles.add_text(self, "", CandlelitStyles.SOFT_LABEL)
	_news.custom_minimum_size.y = 54


func show_session(new_session: TownSession) -> void:
	session = new_session
	_picked = null
	for place in session.town.places:
		_goal = maxi(_goal, place.house_price)
	_gold_bar.max_value = _goal
	refresh()


func tell(text: String) -> void:
	_news.text = text


## Shows the time and bars, which change all the time
func refresh_bars() -> void:
	var run := session.run
	_time.text = TownClock.clock_text(run.minutes)
	_day.text = "Day %d" % session.day()
	_gold_bar.value = run.gold
	_gold_label.text = (
		"%s gold" % CandlelitStyles.number(run.gold)
		if session.has_house()
		else "%s of %s gold" % [CandlelitStyles.number(run.gold), CandlelitStyles.number(_goal)]
	)
	_energy_bar.value = run.energy
	_energy_label.text = "%d energy" % run.energy


func refresh() -> void:
	refresh_bars()
	_build_jobs()
	_build_bag()


func _add_bar(colour: Color) -> Array:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 38
	bar.step = 0.1
	var fill := StyleBoxFlat.new()
	fill.bg_color = colour
	fill.set_corner_radius_all(10)
	bar.add_theme_stylebox_override("fill", fill)
	var back := StyleBoxFlat.new()
	back.bg_color = CandlelitStyles.DUSK
	back.set_corner_radius_all(10)
	bar.add_theme_stylebox_override("background", back)
	add_child(bar)
	var label := CandlelitStyles.add_label(bar, "")
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return [bar, label]


func _build_jobs() -> void:
	CandlelitStyles.clear(_jobs)
	var taken := session.run.requests.filter(
		func(r: TownRequest) -> bool: return r.state == TownRequest.State.TAKEN
	)
	if taken.is_empty():
		CandlelitStyles.add_text(
			_jobs,
			"Nothing yet. People with a “!” on the map need something.",
			CandlelitStyles.SOFT_LABEL
		)
	for request: TownRequest in taken:
		var text := "%s, %d gold" % [request.definition.describe(), request.definition.pay]
		if not session.requests.answers_to(request).is_empty():
			text += ". Ready to hand over"
		elif request.has_deadline():
			text += ", by %s" % _moment_text(request.deadline())
		var button := CandlelitStyles.add_button(_jobs, text, wants_to_visit.emit.bind(request))
		button.icon = request.definition.person.face
		button.add_theme_constant_override("icon_max_width", 52)
		button.add_theme_font_size_override("font_size", 18)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.custom_minimum_size.y = 64


func _moment_text(moment: float) -> String:
	var day := TownClock.day_of(moment)
	var out := TownClock.clock_text(moment)
	if day == session.day():
		return out
	return "%s on day %d" % [out, day]


func _build_bag() -> void:
	var bag := session.run.bag
	_bag_title.text = "Bag, %d of %d slots" % [bag.used_slots(), TownBag.SLOTS]
	CandlelitStyles.clear(_bag)
	if _picked not in bag.contents:
		_picked = null
	for carried in bag.contents:
		_add_tile(carried)
	for i in TownBag.SLOTS - bag.used_slots():
		var empty := Panel.new()
		empty.custom_minimum_size = Vector2(TILE, TILE)
		empty.add_theme_stylebox_override("panel", get_theme_stylebox("disabled", "Button"))
		_bag.add_child(empty)
	_build_item_row()


## Big things show as one tile for each slot they take
func _add_tile(carried: CarriedGoods) -> void:
	for i in carried.goods.slots:
		var tile := CandlelitStyles.add_button(_bag, "", _pick.bind(carried))
		tile.custom_minimum_size = Vector2(TILE, TILE)
		tile.tooltip_text = carried.describe()
		var picture := CandlelitStyles.add_picture(tile, carried.goods.icon, Vector2.ZERO)
		picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, 0, 6)
		if i > 0:
			picture.modulate.a = 0.35
		if carried == _picked:
			tile.add_theme_stylebox_override("normal", tile.get_theme_stylebox("pressed"))
		var mark := "%d" % carried.count if carried.goods.stack > 1 else ""
		if carried.design != null:
			mark = "✦"
		var label := CandlelitStyles.add_label(tile, mark)
		label.add_theme_color_override("font_outline_color", CandlelitStyles.NIGHT)
		label.add_theme_constant_override("outline_size", 10)
		label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, 0, 10)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM


func _pick(carried: CarriedGoods) -> void:
	_picked = carried
	_build_bag()


func _build_item_row() -> void:
	CandlelitStyles.clear(_item_row)
	if _picked == null:
		var is_empty := session.run.bag.contents.is_empty()
		CandlelitStyles.add_label(
			_item_row,
			"Your bag is empty." if is_empty else "Click something in your bag to use it.",
			CandlelitStyles.SOFT_LABEL
		)
		return
	var title := CandlelitStyles.add_text(_item_row, _picked.describe(), CandlelitStyles.SOFT_LABEL)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if _picked.can_be_enchanted():
		CandlelitStyles.add_button(
			_item_row, "Enchant", wants_to_enchant.emit.bind(_picked), CandlelitStyles.GOLD_BUTTON
		)
	CandlelitStyles.add_button(_item_row, "Throw away", session.throw_away.bind(_picked))
