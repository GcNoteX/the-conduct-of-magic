class_name PlacePanel
extends TownPanel

## What the player sees on going into a place: its goods, lessons, beds, or the house for sale

signal wants_rest

const GOODS_COLUMNS := 2

var place: PlaceDefinition

var _slips: Array[StockSlip] = []
var _room: Label
var _count_buttons: Dictionary[int, Button] = {}
## Lessons and the house
var _offers: VBoxContainer


func open(new_session: TownSession, new_place: PlaceDefinition) -> void:
	session = new_session
	place = new_place
	show_person(place.keeper)
	_build()
	refresh()


## Shows what changed. Only lessons and the house are built again: the goods stay where they are,
## so the next one can be bought without waiting.
func refresh() -> void:
	for slip in _slips:
		slip.refresh()
	if _room != null:
		_room.text = "Your bag: %d of %d" % [session.run.bag.used_slots(), TownBag.SLOTS]
	for count in _count_buttons:
		_count_buttons[count].set_pressed_no_signal(count == Settings.interface.buy_count)
	if place.lessons.size() > 0 or place.house_price > 0:
		CandlelitStyles.clear(_offers)
		for lesson in place.lessons:
			_add_lesson(lesson)
		if place.house_price > 0:
			_add_house()


func _build() -> void:
	_slips.clear()
	_count_buttons.clear()
	_room = null
	CandlelitStyles.clear(content)
	CandlelitStyles.add_label(
		content, session.run.name_of(place), CandlelitStyles.INK_HEADING_LABEL
	)
	var is_sold := place.house_price > 0 and session.has_house()
	var words := place.owned_greeting if is_sold else place.greeting
	CandlelitStyles.add_text(content, words, CandlelitStyles.INK_LABEL)
	if place.has_rumours:
		_add_rumour()
	if not place.stock.is_empty():
		_add_counts()
		_add_stock()
	_offers = VBoxContainer.new()
	content.add_child(_offers)
	if place.has_beds:
		_add_big_button(content, "Sleep here", wants_rest.emit, false)
	add_leave_button("Back to the map")


## How many to buy at a time, and how much fits
func _add_counts() -> void:
	var row := HBoxContainer.new()
	content.add_child(row)
	_room = CandlelitStyles.add_label(row, "", CandlelitStyles.INK_SOFT_LABEL)
	_room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	CandlelitStyles.add_label(row, "Buy at a time", CandlelitStyles.INK_SOFT_LABEL)
	for count in Shopping.COUNTS:
		var button := CandlelitStyles.add_button(
			row, Shopping.COUNT_NAMES[count], _choose_count.bind(count), CandlelitStyles.SLIP_BUTTON
		)
		button.toggle_mode = true
		button.custom_minimum_size.x = 56
		_count_buttons[count] = button


func _choose_count(count: int) -> void:
	Settings.interface.buy_count = count
	refresh()


func _add_stock() -> void:
	var grid := GridContainer.new()
	grid.columns = GOODS_COLUMNS
	content.add_child(grid)
	for i in place.stock.size():
		var slip := StockSlip.new(session, place, i)
		grid.add_child(slip)
		_slips.append(slip)


func _add_rumour() -> void:
	var quest := session.quests.next_unmet()
	if quest != null:
		var slip := PanelContainer.new()
		slip.theme_type_variation = CandlelitStyles.SLIP_PANEL
		content.add_child(slip)
		CandlelitStyles.add_text(
			slip, CandlelitStyles.spoken(quest.rumour), CandlelitStyles.INK_LABEL
		)


func _add_lesson(lesson: LessonDefinition) -> void:
	var slip := PanelContainer.new()
	slip.theme_type_variation = CandlelitStyles.SLIP_PANEL
	_offers.add_child(slip)
	var row := HBoxContainer.new()
	slip.add_child(row)
	var dark := PanelContainer.new()
	row.add_child(dark)
	var preview := ShapePreview.new(lesson.shape)
	preview.custom_minimum_size = Vector2(130, 120)
	dark.add_child(preview)
	var title := CandlelitStyles.add_label(
		row, lesson.shape.display_name, CandlelitStyles.INK_HEADING_LABEL
	)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var is_known := session.knows(lesson.shape)
	var learn := CandlelitStyles.add_button(
		row,
		"You know it" if is_known else "Learn for %d gold" % lesson.price,
		session.learn.bind(lesson),
		CandlelitStyles.INK_BUTTON
	)
	learn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	learn.disabled = is_known or session.run.gold < lesson.price


func _add_house() -> void:
	if session.has_house():
		CandlelitStyles.add_text(_offers, "This one is yours now.", CandlelitStyles.INK_LABEL)
		return
	var missing := place.house_price - session.run.gold
	if missing > 0:
		CandlelitStyles.add_text(
			_offers, "You need %d more gold." % missing, CandlelitStyles.INK_SOFT_LABEL
		)
	_add_big_button(
		_offers,
		"Buy the house for %s gold" % CandlelitStyles.number(place.house_price),
		session.buy_house.bind(place),
		missing > 0
	)


func _add_big_button(parent: Control, text: String, action: Callable, disabled: bool) -> void:
	var button := CandlelitStyles.add_button(parent, text, action, CandlelitStyles.GOLD_BUTTON)
	button.custom_minimum_size.y = 60
	button.disabled = disabled
