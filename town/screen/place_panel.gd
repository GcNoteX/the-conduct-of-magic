class_name PlacePanel
extends TownPanel

## What the player sees on going into a place: its goods, lessons, beds, or the house for sale

signal wants_rest

const GOODS_COLUMNS := 2
const ICON_SIZE := Vector2(60, 60)

var place: PlaceDefinition


func open(new_session: TownSession, new_place: PlaceDefinition) -> void:
	session = new_session
	place = new_place
	show_person(place.keeper)
	refresh()


func refresh() -> void:
	CandlelitStyles.clear(content)
	CandlelitStyles.add_label(content, place.display_name, CandlelitStyles.INK_HEADING_LABEL)
	CandlelitStyles.add_text(content, place.greeting, CandlelitStyles.INK_LABEL)
	if place.has_rumours:
		_add_rumour()
	if not place.stock.is_empty():
		_add_stock()
	for lesson in place.lessons:
		_add_lesson(lesson)
	if place.has_beds:
		_add_big_button("Sleep here", wants_rest.emit, false)
	if place.house_price > 0:
		_add_house()
	add_leave_button("Back to the map")


func _add_stock() -> void:
	var grid := GridContainer.new()
	grid.columns = GOODS_COLUMNS
	content.add_child(grid)
	for i in place.stock.size():
		var line := place.stock[i]
		var slip := PanelContainer.new()
		slip.theme_type_variation = CandlelitStyles.SLIP_PANEL
		slip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(slip)
		var row := HBoxContainer.new()
		slip.add_child(row)
		CandlelitStyles.add_picture(row, line.goods.icon, ICON_SIZE)
		var words := VBoxContainer.new()
		words.add_theme_constant_override("separation", 0)
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(words)
		CandlelitStyles.add_label(words, line.goods.display_name, CandlelitStyles.INK_LABEL)
		var left := session.stock_left(place, i)
		var note := "%d left" % left if left > 0 else "Sold out today"
		if line.goods.slots > 1:
			note += ", takes %d slots" % line.goods.slots
		CandlelitStyles.add_label(words, note, CandlelitStyles.INK_SOFT_LABEL)
		var buy := CandlelitStyles.add_button(
			row,
			"%d gold" % line.price if line.price > 0 else "Take one",
			session.buy.bind(place, i),
			CandlelitStyles.INK_BUTTON
		)
		buy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		buy.disabled = not session.can_buy(place, i)
		if left > 0 and not session.run.bag.has_room_for(line.goods):
			buy.text = "Bag full"


func _add_rumour() -> void:
	var quest := session.quests.next_unmet()
	if quest != null:
		var slip := PanelContainer.new()
		slip.theme_type_variation = CandlelitStyles.SLIP_PANEL
		content.add_child(slip)
		CandlelitStyles.add_text(slip, "“%s”" % quest.rumour, CandlelitStyles.INK_LABEL)


func _add_lesson(lesson: LessonDefinition) -> void:
	var slip := PanelContainer.new()
	slip.theme_type_variation = CandlelitStyles.SLIP_PANEL
	content.add_child(slip)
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
		CandlelitStyles.add_text(content, "This one is yours now.", CandlelitStyles.INK_LABEL)
		return
	var missing := place.house_price - session.run.gold
	if missing > 0:
		CandlelitStyles.add_text(
			content, "You need %d more gold." % missing, CandlelitStyles.INK_SOFT_LABEL
		)
	_add_big_button(
		"Buy the house for %s gold" % CandlelitStyles.number(place.house_price),
		session.buy_house.bind(place),
		missing > 0
	)


func _add_big_button(text: String, action: Callable, disabled: bool) -> void:
	var button := CandlelitStyles.add_button(content, text, action, CandlelitStyles.GOLD_BUTTON)
	button.custom_minimum_size.y = 60
	button.disabled = disabled
