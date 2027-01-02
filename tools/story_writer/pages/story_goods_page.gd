@tool
class_name StoryGoodsPage
extends StoryPage

## Everything that can be bought and carried, and for the open one where it's sold and who asks
## for it

var _uses: VBoxContainer


func _sign() -> Array:
	var goods := desk.world().goods
	if shown == null or shown not in goods:
		shown = goods[0] if not goods.is_empty() else null
	return [shown]


func _build() -> void:
	_build_list("New goods…", ask_for_new)
	_build_sheet()


## New goods start as a copy of others, so the writer only changes what is different
func ask_for_new() -> void:
	var picker := StoryPicker.new(desk, "What is it most like?")
	for goods in desk.world().goods:
		picker.add_option(StoryWorld.title_of(goods), goods, goods)
	picker.picked.connect(_ask_for_name)
	desk.wants_sheet.emit(picker)


func _ask_for_name(like: GoodsDefinition) -> void:
	StoryAsk.open(
		desk,
		"New goods, like %s" % like.counted(1),
		"What are they called? Everything else starts out the same.",
		"",
		func(name: String) -> void: desk.go_to(desk.shop_maker.copy_goods(like, name))
	)


func _refresh_list() -> void:
	CandlelitStyles.clear(_list)
	for goods in desk.world().goods:
		var sellers: Array[String] = []
		sellers.assign(desk.world().sellers_of(goods).map(StoryWorld.title_of))
		var note := StoryInUse.list_names(sellers) if not sellers.is_empty() else "Not sold yet"
		if goods in desk.document.dirty_files():
			note += ", not saved"
		_add_row(goods, goods, StoryWorld.title_of(goods), note, open.bind(goods))
	if shown != null:
		_refresh_uses()


func _rebuild() -> void:
	CandlelitStyles.clear(_sheet)
	var goods := shown as GoodsDefinition
	if goods == null:
		return
	var top := StoryLook.box(_sheet, 8, true)
	StoryLook.label(top, "Something to buy and carry", CandlelitStyles.INK_HEADING_LABEL)
	StoryLook.gap(top)
	StoryLook.button(top, "Copy", _ask_for_name.bind(goods))
	StoryLook.button(top, "Delete", func() -> void: StoryAsk.delete(desk, goods))
	var card := StoryLook.box(StoryLook.panel(_sheet, StoryLook.CARD_PANEL), 12)
	StoryForm.fill(card, desk, goods)
	_uses = StoryLook.box(StoryLook.panel(_sheet, StoryLook.CARD_PANEL), 4) as VBoxContainer


func _refresh_uses() -> void:
	CandlelitStyles.clear(_uses)
	var goods := shown as GoodsDefinition
	StoryLook.label(_uses, "Where it’s sold", CandlelitStyles.INK_HEADING_LABEL)
	for place in desk.world().sellers_of(goods):
		for line in place.stock:
			if line.goods == goods:
				var words := "%s: %d gold, %d each morning"
				var text := words % [StoryWorld.title_of(place), line.price, line.each_morning]
				_add_link(text, desk.go_to.bind(place, line, &"price"))
	var sell := StoryLook.button(_uses, "Sell it somewhere…", _ask_where, StoryLook.CHIP_BUTTON)
	sell.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var askers := desk.world().askers_for(goods)
	if askers.is_empty():
		return
	StoryLook.label(_uses, "Who asks for it", CandlelitStyles.INK_HEADING_LABEL)
	for asker in askers:
		_add_link(StoryWorld.name_of(asker), desk.go_to.bind(asker))


func _add_link(text: String, action: Callable) -> void:
	StoryLook.button(_uses, text, action).alignment = HORIZONTAL_ALIGNMENT_LEFT


func _ask_where() -> void:
	var goods := shown as GoodsDefinition
	var picker := StoryPicker.new(desk, "Who sells it?")
	var sellers := desk.world().sellers_of(goods)
	for place in desk.world().town.places:
		if place not in sellers:
			picker.add_option(StoryWorld.title_of(place), place, place.keeper)
	picker.picked.connect(
		func(place: PlaceDefinition) -> void:
			desk.go_to(place, desk.shop_maker.sell(place, goods), &"price")
	)
	desk.wants_sheet.emit(picker)
