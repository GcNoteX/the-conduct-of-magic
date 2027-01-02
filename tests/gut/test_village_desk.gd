extends VillagePlayed

## The inspecting desk: dragging things, comparing them and deciding

const ON_THE_DESK := Vector2(1150, 750)
const ON_THE_LEDGE := Vector2(300, 900)
const THE_PERSON := Vector2(330, 400)


func test_the_card_opens_the_inspecting_desk() -> void:
	var visitor := await _somebody()
	await _inspect()
	assert_eq(screen.current_stage(), screen.inspecting)
	assert_eq(screen.inspecting.visitor, visitor)
	_click(_thing_with("They keep waiting"))
	assert_eq(screen.current_stage(), screen.shop)
	assert_has(session.run.inside, visitor)


func test_things_open_on_the_desk_and_are_small_on_the_ledge() -> void:
	await _somebody()
	await _inspect()
	var card := _thing_with("Their card") as DeskThing
	assert_false(card.is_open)
	_drag(card, ON_THE_DESK)
	assert_true(card.is_open)
	assert_true(InspectingStage.DESK.encloses(card.get_rect()))
	_drag(card, ON_THE_LEDGE)
	assert_false(card.is_open)
	await wait_seconds(0.5)
	assert_almost_eq(card.get_rect().end.y, InspectingStage.LEDGE.end.y, 1.0, "falls down")
	_click(card)
	assert_true(card.is_open, "a click opens it too")


func test_a_thing_let_go_at_the_edge_stays_on_the_desk() -> void:
	await _somebody()
	await _inspect()
	var card := _thing_with("Their card") as DeskThing
	for at: Vector2 in [Vector2(1900, 1070), Vector2(1900, 10), Vector2(720, 10)]:
		_drag(card, at)
		assert_true(InspectingStage.DESK.grow(1.0).encloses(card.get_rect()), str(at))


func test_handing_the_item_back_says_no() -> void:
	var visitor := await _somebody()
	await _inspect()
	_drag(_thing_with("Their card"), THE_PERSON)
	assert_has(session.run.inside, visitor, "the card alone says nothing")
	_drag(_item_of(visitor), THE_PERSON)
	assert_eq(screen.current_stage(), screen.shop)
	assert_does_not_have(session.run.inside, visitor)
	assert_eq(session.run.today.turned_away, 1)


func test_the_card_is_enough_if_they_brought_nothing() -> void:
	var visitor := await _somebody()
	visitor.brings_item = false
	await _inspect()
	_drag(_thing_with("Their card"), THE_PERSON)
	assert_does_not_have(session.run.inside, visitor)


func test_the_item_in_the_tray_does_it() -> void:
	var visitor := await _somebody()
	await _inspect()
	_drag(_item_of(visitor), InspectingStage.TRAY.get_center())
	assert_eq(session.run.job, visitor)
	assert_eq(screen.current_stage(), screen.shop)


func test_comparing_shows_what_is_not_allowed() -> void:
	var visitor := await _somebody()
	visitor.goods = _weapon()
	await _inspect()
	for thing: String in ["Their card", "The rulebook", visitor.goods.display_name]:
		_click(_thing_with(thing))
	_drag(_item_of(visitor), ON_THE_DESK)
	_click(_thing_with("Compare"))
	assert_false(
		_things().any(func(t: VillageThing) -> bool: return t is DeskThing), "nothing moves now"
	)
	_click(_fact(OrderRule.Fact.GROUP))
	assert_eq(_finding(), "")
	_click(_fact(OrderRule.Fact.ITEM))
	assert_eq(_finding(), screen.village.rules[0].finding)
	_click(_fact(OrderRule.Fact.ENCHANTMENT))
	assert_eq(_finding(), "", "a third one starts again")
	_act(&"ui_cancel", true)
	assert_false(screen.inspecting.is_comparing)


func test_the_rulebook_has_more_pages() -> void:
	await _somebody()
	await _inspect()
	_click(_thing_with("The rulebook"))
	_click(_thing_with("Next page"))
	assert_false(_things().any(func(t: VillageThing) -> bool: return t.hint == "Next page"))
	_thing_with("Page before")
	_click(_thing_with("Back to the shop"))
	await _inspect()
	_thing_with("Page before")


func _item_of(visitor: ShopOrder) -> VillageThing:
	return _thing_with(visitor.goods.display_name)


func _weapon() -> GoodsDefinition:
	return screen.village.items.filter(func(g: GoodsDefinition) -> bool: return g.is_weapon)[0]


func _fact(fact: OrderRule.Fact) -> FactSpot:
	for thing in _things():
		if thing is FactSpot and thing.fact == fact:
			return thing
	fail_test("can't compare %d" % fact)
	return null


## What comparing two things has shown
func _finding() -> String:
	for slip in screen.inspecting._marks.get_children():
		if not slip.is_queued_for_deletion():
			return (slip.get_child(0) as Label).text
	return ""
