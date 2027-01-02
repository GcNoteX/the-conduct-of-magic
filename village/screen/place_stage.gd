class_name PlaceStage
extends VillageStage

## Somewhere in the village, up close: whoever is there stands behind a counter with what they
## have to sell or teach laid out on it. Picking something buys it.

signal left

const COUNTER_EDGE := 776.0
const KEEPER_AT := Vector2(560, COUNTER_EDGE)
const BUBBLE_AT := Vector2(1130, 400)
const SIGN_AT := Vector2(150, 1040)
const PURSE_AT := Vector2(1790, 1050)
const GOODS_MIDDLE := Vector2(970, 985)
const GOODS_STEP := 230.0
const GOODS_HEIGHT := 150.0
const NOTE_OFFSET := 32.0
const OUTLINE := 12
const PRICE_SIZE := 28

var place: VillagePlace

var _art: ShopArt
var _view: TextureRect
var _keeper := VisitorView.new()
var _bubble: TextureRect
var _speech: Label
var _gold: Label
var _goods := Control.new()


func _init(art: ShopArt) -> void:
	super()
	_art = art
	_view = add_picture(null)
	_keeper.position = KEEPER_AT
	add_child(_keeper)
	add_picture(art.counter, Vector2(0, PAINTED.y - art.counter.get_height()))
	_bubble = add_picture(art.bubble, BUBBLE_AT - art.bubble.get_size() * Vector2(0.5, 1.0))
	_speech = write_on(_bubble, "", Rect2(34, 22, art.bubble.get_width() - 68, 206), 29)
	var back := add_thing(art.sign_closed, SIGN_AT)
	back.hint = "Back to the village"
	back.picked.connect(left.emit)
	write_on(back, "Back", Rect2(10, 62, 198, 96), 40, Color.WHITE)
	var purse := add_thing(art.purse, PURSE_AT)
	purse.hint = "What you have"
	_gold = write_on(purse, "", Rect2(30, 66, 110, 70), 36, CandlelitStyles.BRIGHT_GOLD)
	_goods.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_goods)


func open(new_session: VillageSession, new_place: VillagePlace) -> void:
	show_session(new_session)
	place = new_place
	_view.texture = place.view
	_keeper.show_person(place.keeper)
	_keeper.come()
	_say(place.greeting)
	refresh()


func refresh() -> void:
	if place == null:
		return
	_gold.text = CandlelitStyles.number(session.run.gold)
	CandlelitStyles.clear(_goods)
	var count := place.stock.size() + place.lessons.size()
	var at := GOODS_MIDDLE - Vector2(GOODS_STEP * (count - 1) / 2.0, 0.0)
	for i in place.stock.size():
		_add_goods(i, at)
		at.x += GOODS_STEP
	for lesson in place.lessons:
		_add_lesson(lesson, at)
		at.x += GOODS_STEP


func _add_goods(index: int, at: Vector2) -> void:
	var line := place.stock[index]
	var left_over := session.stock_left(place, index)
	var thing := _lay_out(line.goods.icon, at)
	var have := (
		session.bench.reagent_count(line.goods.reagent)
		if line.goods.reagent != null
		else session.bench.item_count(line.goods)
	)
	thing.hint = "%s, %d left. You have %d." % [line.goods.display_name, left_over, have]
	thing.set_dark(not session.can_buy(place, index))
	_write_price(thing, "%d gold" % line.price if left_over > 0 else "Sold out")
	thing.picked.connect(_on_goods_picked.bind(index))


func _add_lesson(lesson: LessonDefinition, at: Vector2) -> void:
	var thing := _lay_out(_art.book, at)
	var knows := session.knows(lesson.shape)
	thing.hint = "%s. %s." % [lesson.shape.display_name, lesson.shape.summary]
	thing.set_dark(knows or session.run.gold < lesson.price)
	var price := "%d gold" % lesson.price if lesson.price > 0 else "Free"
	_write_price(thing, "%s\n%s" % [lesson.shape.display_name, "You know it" if knows else price])
	thing.picked.connect(_on_lesson_picked.bind(lesson))


func _on_goods_picked(index: int) -> void:
	if session.buy(place, index):
		SoundPlayer.play(Sounds.COINS_PAID)
	else:
		_refuse()


func _on_lesson_picked(lesson: LessonDefinition) -> void:
	if session.learn(lesson):
		SoundPlayer.play(Sounds.SOMETHING_LEARNED)
	elif not session.knows(lesson.shape):
		_refuse()


func _refuse() -> void:
	SoundPlayer.play(Sounds.OFFER_WRONG)
	_keeper.talk()


func _say(text: String) -> void:
	_speech.text = CandlelitStyles.spoken(text)
	_keeper.talk()


func _lay_out(texture: Texture2D, at: Vector2) -> VillageThing:
	var out := VillageThing.new()
	out.show_texture(texture, minf(1.0, GOODS_HEIGHT / texture.get_height()))
	out.stand_at(at)
	_goods.add_child(out)
	return out


func _write_price(thing: VillageThing, text: String) -> void:
	var label := thing.add_note(
		text, Vector2(thing.size.x / 2.0, thing.size.y + NOTE_OFFSET), PRICE_SIZE
	)
	label.add_theme_constant_override(&"outline_size", OUTLINE)
	label.add_theme_color_override(&"font_outline_color", CandlelitStyles.INK)
