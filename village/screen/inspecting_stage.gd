class_name InspectingStage
extends TableStage

## The inspecting table: a visitor's card and what they brought, beside the rulebook. The player
## checks one against the other and says yes or no.

const RULEBOOK_AT := Vector2(1060, 262)
const PAGES: Array[Rect2] = [Rect2(42, 48, 272, 340), Rect2(372, 48, 272, 340)]
const RULE_SIZE := 27
const HEADING_SIZE := 34
const HEADING_ROOM := 62.0
const CARD_AT := Vector2(1620, 210)
const PHOTO := Rect2(36, 37, 152, 224)
const PHOTO_MARGIN := 10.0
const NAME := Rect2(222, 48, 236, 54)
const GROUP := Rect2(222, 112, 236, 50)
const MAT_AT := Vector2(1120, 765)
const ITEM_SIZE := 340.0
const ITEM_AT := Vector2(1120, 735)
const ITEM_NAME := Rect2(40, 374, 700, 52)
const YES_AT := Vector2(1715, 590)
const NO_AT := Vector2(1715, 740)
const LATER_AT := Vector2(1715, 890)
const CANDLE_AT := Vector2(625, 1062)
const PRICE := Rect2(550, 850, 150, 60)

var visitor: ShopOrder


func open(new_session: VillageSession, new_visitor: ShopOrder) -> void:
	show_session(new_session)
	visitor = new_visitor
	_person.show_look(visitor.look)
	_fit_person()
	_person.come()
	_say(visitor.words)
	refresh()


func refresh() -> void:
	super()
	CandlelitStyles.clear(_table)
	if visitor == null:
		return
	_lay_rulebook()
	_lay_card()
	_lay_item()
	var why_not := session.why_not(visitor)
	var yes := _add_plaque(art.plaque_yes, YES_AT, "I’ll do it")
	yes.hint = why_not if not why_not.is_empty() else "Take it, and give it back enchanted"
	yes.set_dark(not why_not.is_empty())
	yes.picked.connect(_on_yes)
	var no := _add_plaque(art.plaque_no, NO_AT, "No, sorry")
	no.hint = "Send them away"
	no.picked.connect(_on_no)
	var later := _add_plaque(art.plaque_later, LATER_AT, "One moment")
	later.hint = "Back to the shop. They keep waiting."
	later.picked.connect(left.emit)


func _on_yes() -> void:
	if session.take(visitor):
		SoundPlayer.play(Sounds.STALL_PACKED)
		left.emit()
	else:
		_person.talk()
		SoundPlayer.play(Sounds.OFFER_WRONG)


func _on_no() -> void:
	session.turn_away(visitor)
	left.emit()


func _lay_rulebook() -> void:
	var book := _lay(art.rulebook, RULEBOOK_AT)
	for i in mini(PAGES.size(), session.village.rulebook_pages.size()):
		var text := session.village.rulebook_pages[i]
		var area := PAGES[i]
		_write_left(
			book,
			text.get_slice("\n", 0),
			Rect2(area.position, Vector2(area.size.x, HEADING_ROOM)),
			HEADING_SIZE
		)
		area = area.grow_side(SIDE_TOP, -HEADING_ROOM)
		_write_left(book, text.substr(text.find("\n") + 1), area, RULE_SIZE)


func _lay_card() -> void:
	var is_garrison := visitor.is_from_garrison()
	var card := _lay(art.card_garrison if is_garrison else art.card_villager, CARD_AT)
	var photo := Control.new()
	photo.position = PHOTO.position
	photo.size = PHOTO.size
	photo.clip_contents = true
	photo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(photo)
	var head := TextureRect.new()
	head.texture = visitor.look.head.drawing(visitor.look.skin, visitor.look.hair)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	head.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	photo.add_child(head)
	head.position = Vector2.ONE * PHOTO_MARGIN
	head.size = PHOTO.size - Vector2.ONE * PHOTO_MARGIN * 2.0
	_write_left(card, visitor.person_name, NAME, 38)
	_write_left(card, "Garrison" if is_garrison else "Villager", GROUP, 29)


func _lay_item() -> void:
	var mat := _lay(art.mat, MAT_AT)
	var text := visitor.goods.display_name
	if not visitor.brings_item:
		text = "%s, from your shelf: you have %d" % [text, session.bench.item_count(visitor.goods)]
	write_on(mat, text, ITEM_NAME, 30, CandlelitStyles.CREAM)
	var icon := visitor.goods.icon
	var item := _lay(icon, ITEM_AT, ITEM_SIZE / maxf(icon.get_width(), icon.get_height()))
	item.set_dark(not session.bench.has_item_for(visitor))
	var candle := _lay(VillageScreen.candle_for(art, session.patience_left(visitor)), CANDLE_AT)
	candle.stand_at(CANDLE_AT)
	var price := write_on(_table, "%d gold" % visitor.price, PRICE, 30, CandlelitStyles.BRIGHT_GOLD)
	outline(price)


func _write_left(on: Control, text: String, area: Rect2, font_size: int) -> void:
	var out := write_on(on, text, area, font_size)
	out.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	out.vertical_alignment = VERTICAL_ALIGNMENT_TOP
