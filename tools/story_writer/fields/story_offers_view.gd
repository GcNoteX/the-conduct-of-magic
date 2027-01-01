@tool
class_name StoryOffersView
extends StoryFieldView

## What a place has to offer, one row each: goods with their price and how many there are each
## morning, or enchantments to learn. The page is built again when a row comes or goes.


func take_focus() -> void:
	_open()


func _build() -> void:
	var offers: Array = value()
	if not offers.is_empty():
		_add_heads()
	for offer: Resource in offers:
		var property := &"goods" if offer is StockLine else &"shape"
		StoryFieldView.add(self, desk, offer, StoryField.new(property, StoryField.Kind.OFFER, ""))
	var add := StoryLook.button(self, field.help, _open, StoryLook.CHIP_BUTTON)
	add.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


## What the numbers are, over the first row
func _add_heads() -> void:
	var row := StoryLook.box(self, StoryOfferRow.GAP, true)
	var scale_now := StoryLook.scale_of(self)
	StoryLook.gap(row)
	var names: Array[String] = ["Gold"]
	if field.property == &"stock":
		names.append("A day")
	for name in names:
		var head := StoryLook.label(row, name)
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		head.custom_minimum_size.x = StoryNumberView.BARE_WIDTH * scale_now
	var tools := Control.new()
	tools.custom_minimum_size.x = StoryOfferRow.TOOLS_WIDTH * scale_now
	row.add_child(tools)


func _open() -> void:
	if field.property == &"stock":
		_open_goods()
	else:
		_open_shapes()


func _open_goods() -> void:
	var place := thing as PlaceDefinition
	var picker := StoryPicker.new(desk, "What is for sale at “%s”?" % StoryWorld.title_of(place))
	for goods in desk.world().goods:
		var here := place.stock.any(func(l: StockLine) -> bool: return l.goods == goods)
		var note := "Here already" if here else ""
		picker.add_option(StoryWorld.title_of(goods), goods, goods, note)
	picker.picked.connect(
		func(goods: GoodsDefinition) -> void:
			for line in place.stock:
				if line.goods == goods:
					desk.go_to(place, line, &"price")
					return
			desk.go_to(place, desk.shop_maker.sell(place, goods), &"price")
	)
	desk.wants_sheet.emit(picker)


func _open_shapes() -> void:
	var place := thing as PlaceDefinition
	var picker := StoryPicker.new(desk, "What can be learned at “%s”?" % StoryWorld.title_of(place))
	for shape in desk.world().shapes:
		picker.add_option(shape.display_name, shape, shape, _where_taught(shape))
	picker.picked.connect(
		func(shape: EnchantmentShape) -> void:
			for lesson in place.lessons:
				if lesson.shape == shape:
					desk.go_to(place, lesson, &"price")
					return
			desk.go_to(place, desk.shop_maker.teach(place, shape), &"price")
	)
	desk.wants_sheet.emit(picker)


func _where_taught(shape: EnchantmentShape) -> String:
	if shape in desk.world().town.start_shapes:
		return "Known already"
	var teachers := desk.checker.recipes.teachers(shape)
	if teachers.is_empty():
		return "Nobody teaches it yet"
	return "Here already" if thing in teachers else StoryWorld.title_of(teachers[0])
