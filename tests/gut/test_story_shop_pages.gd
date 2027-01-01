extends GutTest

## The pages of the story tool for places and goods, used as the writer would

const WRITER := preload("res://tools/story_writer/story_writer.tscn")

var _writer: StoryWriter
var _desk: StoryDesk


func before_each() -> void:
	StoryCopy.make()
	_writer = WRITER.instantiate()
	_writer.folder = StoryCopy.FOLDER
	add_child_autofree(_writer)
	await wait_physics_frames(2)
	_desk = _writer.desk


func test_adding_something_to_sell_puts_the_cursor_in_its_price() -> void:
	var inn := _place(&"inn")
	_writer.go_to(inn)
	var view := _view(inn, &"stock") as StoryOffersView
	view.take_focus()
	await wait_process_frames(2)
	(_writer._sheet as StoryPicker)._search.text_submitted.emit("Ruby")
	await wait_process_frames(6)
	assert_eq(inn.stock.size(), 1)
	var price := _view(inn.stock[0], &"price") as StoryNumberView
	assert_true(price._line.has_focus())
	price._line.text = "7"
	price._line.text_changed.emit("7")
	assert_eq(inn.stock[0].price, 7)
	_writer.desk.document.undo()
	_writer.desk.document.undo()
	assert_eq(_writer._told._words.text, "Undid “Something to sell” in The inn.")
	await wait_process_frames(2)
	assert_false(_writer.is_dirty())


func test_picking_what_is_sold_already_adds_nothing() -> void:
	var market := _place(&"market")
	var count := market.stock.size()
	_writer.go_to(market)
	_view(market, &"stock").take_focus()
	await wait_process_frames(2)
	(_writer._sheet as StoryPicker)._search.text_submitted.emit("Ruby")
	assert_eq(market.stock.size(), count)
	assert_false(_writer.is_dirty())


func test_rows_follow_the_order_of_the_list() -> void:
	var market := _place(&"market")
	_writer.go_to(market)
	var first := market.stock[0]
	_desk.document.move(market, &"stock", first, 1)
	await wait_process_frames(2)
	var rows := _page().fields().filter(
		func(v: StoryFieldView) -> bool: return v is StoryOfferRow and v.thing is StockLine
	)
	assert_eq(rows.map(func(v: StoryFieldView) -> Resource: return v.thing), market.stock)
	assert_eq(rows[1].thing, first)


func test_what_is_wrong_with_a_price_is_said_in_its_row() -> void:
	var line := _place(&"market").stock[0]
	_writer.go_to(_place(&"market"))
	_desk.document.set_value(line, &"price", 1, "Price")
	_desk.check()
	var row := _view(line, &"goods") as StoryOfferRow
	assert_true(row._warning.visible)
	assert_string_contains(row._warning.text, "gold for nothing")
	assert_eq(row._warning.theme_type_variation, StoryLook.NOTE_LABEL)


func test_the_house_shows_its_fields_only_while_it_is_for_sale() -> void:
	var inn := _place(&"inn")
	_writer.go_to(inn)
	assert_null(_view(inn, &"house_price"))
	_desk.shop_maker.set_house_for_sale(inn, true)
	assert_not_null(_view(inn, &"house_price"))
	assert_not_null(_view(inn, &"owned_greeting"))
	_desk.shop_maker.set_house_for_sale(inn, false)
	assert_null(_view(inn, &"house_price"))


func test_undoing_a_new_place_stops_putting_it_somewhere() -> void:
	_desk.wants_map.emit(_desk.shop_maker.add_place("Test shop", Vector2(700, 1300)))
	var board := (_page() as StoryMapPage).board
	assert_true(board.is_placing)
	_desk.document.undo()
	assert_false(board.is_placing)
	assert_null(board.selected)


func test_deleting_what_is_needed_says_why_and_keeps_it() -> void:
	StoryAsk.delete(_desk, _place(&"market"))
	assert_true(_writer._sheet is StoryAsk)
	assert_not_null(_place(&"market"))
	assert_false(_writer.is_dirty())


func test_goods_always_have_a_name_and_sensible_numbers() -> void:
	var goods := _desk.world().goods[0]
	_writer.go_to(goods)
	var line := (_view(goods, &"display_name") as StoryLineView)._line
	line.text = ""
	line.text_changed.emit("")
	assert_ne(goods.display_name, "")
	_desk.check()
	var slots := (_view(goods, &"slots") as StoryNumberView)._line
	slots.text = "9"
	slots.text_changed.emit("9")
	assert_eq(goods.slots, 4)


func test_what_goods_are_made_of_is_picked_from_what_there_is() -> void:
	var goods := _desk.world().goods[0]
	_writer.go_to(goods)
	for essence in _desk.world().essences:
		(_view(goods, &"essence") as StoryChoiceView)._pick(essence)
		assert_eq(goods.essence, essence)


func _page() -> StoryPage:
	return _writer._pages[_writer._tab]


func _view(thing: Resource, property: StringName) -> StoryFieldView:
	for view in _page().fields():
		if view.thing == thing and view.field.property == property:
			return view
	return null


func _place(id: StringName) -> PlaceDefinition:
	for place in _desk.world().town.places:
		if place.id == id:
			return place
	return null
