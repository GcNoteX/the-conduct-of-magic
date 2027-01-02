class_name PlaceStage
extends TableStage

## Somewhere in the village: whoever is there, and what they have to sell or teach laid out on a
## mat. Picking something buys it.

const MAT_AT := Vector2(1310, 500)
const MAT_SCALE := 1.42
const GOODS_MIDDLE := Vector2(1310, 470)
const GOODS_STEP := Vector2(250, 290)
const GOODS_IN_A_ROW := 4
const GOODS_SIZE := 170.0
const PRICE_DROP := 26.0
const PRICE_SIZE := 28
const BACK_AT := Vector2(1715, 980)
const PURSE_HERE := Vector2(840, 1060)

var place: VillagePlace


func _init(new_art: ShopArt) -> void:
	super(new_art)
	add_purse(art, PURSE_HERE)


func open(new_session: VillageSession, new_place: VillagePlace) -> void:
	show_session(new_session)
	place = new_place
	_view.texture = place.view
	_person.show_person(place.keeper)
	_fit_person()
	_person.come()
	_say(place.greeting)
	refresh()


func refresh() -> void:
	super()
	CandlelitStyles.clear(_table)
	if place == null:
		return
	var back := _add_plaque(art.plaque_later, BACK_AT, "Goodbye")
	back.hint = "Back to the village"
	back.picked.connect(left.emit)
	var count := place.stock.size() + place.lessons.size()
	if count == 0:
		return
	_lay(art.mat, MAT_AT, MAT_SCALE)
	for i in place.stock.size():
		_add_goods(i, _spot(i, count))
	for i in place.lessons.size():
		_add_lesson(place.lessons[i], _spot(place.stock.size() + i, count))


## Where the next thing goes: in rows, with every row in the middle
static func _spot(index: int, count: int) -> Vector2:
	var rows := ceili(count / float(GOODS_IN_A_ROW))
	var row := index / GOODS_IN_A_ROW
	var in_row := mini(GOODS_IN_A_ROW, count - row * GOODS_IN_A_ROW)
	var from_middle := Vector2(index % GOODS_IN_A_ROW - (in_row - 1) / 2.0, row - (rows - 1) / 2.0)
	return GOODS_MIDDLE + GOODS_STEP * from_middle


func _add_goods(index: int, at: Vector2) -> void:
	var line := place.stock[index]
	var left_over := session.stock_left(place, index)
	var thing := _lay_goods(line.goods.icon, at)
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
	var thing := _lay_goods(art.book, at)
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
	_person.talk()


func _lay_goods(texture: Texture2D, at: Vector2) -> VillageThing:
	return _lay(texture, at, GOODS_SIZE / maxf(texture.get_width(), texture.get_height()))


func _write_price(thing: VillageThing, text: String) -> void:
	var label := thing.add_note(text, Vector2.ZERO, PRICE_SIZE)
	label.position = Vector2(
		(thing.size.x - label.size.x) / 2.0, (thing.size.y + GOODS_SIZE) / 2.0 + PRICE_DROP / 2.0
	)
	outline(label)
