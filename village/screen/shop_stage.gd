class_name ShopStage
extends VillageStage

## The uncle's shop, seen from behind the counter. A visitor's paper and item lie on the counter;
## the paper goes on the cord to take the job, or back to them. Work is picked from the cord, and
## finished items are handed over the counter. The rules are in VillageSession.

signal wants_to_enchant(order: ShopOrder)
signal wants_menu
## The player has read the page for the day and goes outside
signal went_out

const COUNTER_EDGE := 776.0
const VISITOR_AT := Vector2(760, COUNTER_EDGE)
const VISITOR_AREA := Rect2(530, 150, 460, 620)
const CORD_AREA := Rect2(1080, 16, 810, 190)
const PAPER_AT := Vector2(660, 1066)
const PAPER_TILT := -0.04
const ITEM_AT := Vector2(990, 1030)
const BUBBLE_AT := Vector2(1296, 575)
const CLOTH_AT := Vector2(1500, 1030)
const SLIP_FIRST := Vector2(1162, 218)
const SLIP_STEP := Vector2(127, 0)
const CORD_SAG := 22.0
const READY_FIRST := Vector2(1230, 985)
const READY_STEP := Vector2(112, 0)
const READY_SCALE := 0.56
const SIGN_AT := Vector2(1262, 742)
const PURSE_AT := Vector2(150, 1050)
const NOTEBOOK_AT := Vector2(376, 1050)
const BOARD_AT := Vector2(240, 270)
const JARS: Array[Vector2] = [
	Vector2(140, 426), Vector2(338, 426), Vector2(140, 560), Vector2(338, 560)
]
## How many of a reagent there are at least, for a jar to look that full
const JAR_LEVELS: Array[int] = [0, 1, 4, 8]
## How long a visitor stays after the last word, and until the next comes in
const GOODBYE_SECONDS := 1.2
const NEXT_SECONDS := 0.5
const DROP_SECONDS := 0.28
const DROP_FROM := Vector2(0, -70)
const PAGE_SCALE := 2.0

var art: ShopArt

var visitor_view := VisitorView.new()
var page: VillageThing

var _bubble: TextureRect
var _speech: Label
var _paper: VillageThing
var _loose := Control.new()
var _front := Control.new()
var _cord: VillageThing
var _person: VillageThing
var _rules: VillageThing
var _sign: VillageThing
var _purse: VillageThing
var _gold: Label
var _day: Label
var _jars: Array[VillageThing] = []
var _jar_notes: Array[Label] = []
var _shown: ShopOrder
var _leaving := 0.0
var _until_next := 0.0


func _init(new_art: ShopArt) -> void:
	super()
	art = new_art
	add_picture(art.back)
	_rules = add_thing(art.rule_board, BOARD_AT)
	_build_jars()
	_sign = add_thing(art.sign_open, SIGN_AT)
	_sign.picked.connect(_on_sign_picked)
	_cord = _add_target(CORD_AREA)
	_cord.has_hint_above = false
	_cord.given.connect(func(_paper_thing: VillageThing) -> void: session.take_order())
	_person = _add_target(VISITOR_AREA)
	_person.given.connect(_on_given_to_person)
	visitor_view.position = VISITOR_AT
	add_child(visitor_view)
	add_picture(art.counter, Vector2(0, PAINTED.y - art.counter.get_height()))
	_bubble = add_picture(art.bubble)
	_bubble.position = BUBBLE_AT - Vector2(art.bubble.get_width() / 2.0, art.bubble.get_height())
	_speech = write_on(_bubble, "", Rect2(34, 22, art.bubble.get_width() - 68, 206), 29)
	_bubble.hide()
	add_picture(art.cloth, CLOTH_AT - Vector2(art.cloth.get_width() / 2.0, art.cloth.get_height()))
	_purse = add_thing(art.purse, PURSE_AT)
	_purse.hint = "What you have earned"
	_gold = write_on(_purse, "", Rect2(30, 66, 110, 70), 36, CandlelitStyles.BRIGHT_GOLD)
	var notebook := add_thing(art.notebook, NOTEBOOK_AT)
	notebook.hint = "Save, settings and leaving"
	notebook.picked.connect(wants_menu.emit)
	_day = write_on(notebook, "", Rect2(48, 34, 140, 76), 26)
	_day.rotation = -0.1
	add_child(_loose)
	add_child(_front)
	for layer: Control in [_loose, _front]:
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_session(new_session: VillageSession) -> void:
	super(new_session)
	_shown = null
	_leaving = 0.0
	_until_next = NEXT_SECONDS
	visitor_view.hide()
	_bubble.hide()
	for child in _rules.get_children():
		if child is Label:
			child.queue_free()
	var lines: PackedStringArray = []
	for rule in session.village.rules:
		lines.append(rule.text)
	write_on(_rules, "\n\n".join(lines), Rect2(30, 66, 200, 176), 21, CandlelitStyles.CREAM)
	session.visitor_changed.connect(_on_visitor_changed)


func _process(delta: float) -> void:
	if session == null or not is_visible_in_tree() or not session.is_shop_open():
		return
	if _leaving > 0.0:
		_leaving -= delta
		if _leaving <= 0.0:
			visitor_view.leave()
			_bubble.hide()
			_until_next = NEXT_SECONDS
	elif session.visitor == null and not session.can_close():
		_until_next -= delta
		if _until_next <= 0.0:
			session.call_next()


func refresh() -> void:
	_gold.text = CandlelitStyles.number(session.run.gold)
	_day.text = "Day %d" % session.run.day
	_speech.text = CandlelitStyles.spoken(session.speech)
	_refresh_jars()
	CandlelitStyles.clear(_loose)
	_paper = null
	_lay_out_ready()
	_lay_out_cord()
	if session.visitor != null:
		_lay_out_visitor()
	_person.hint = "Hand it over" if session.is_collecting() else "Turn them away"
	_cord.hint = "Take the job"
	_sign.show_texture(art.sign_open if _is_open() else art.sign_closed)
	_sign.stand_at(SIGN_AT)
	_refresh_sign()
	CandlelitStyles.clear(_front)
	page = null
	if not session.is_shop_open():
		_build_page()


## The paper the visitor put on the counter, or null
func paper() -> VillageThing:
	return _paper


func targets() -> Dictionary[StringName, VillageThing]:
	return {&"cord": _cord, &"person": _person, &"sign": _sign}


func things() -> Array[VillageThing]:
	if page != null:
		return [page]
	return super()


func _on_visitor_changed() -> void:
	if session.visitor == null:
		_leaving = GOODBYE_SECONDS
		visitor_view.talk()
		return
	_shown = session.visitor
	visitor_view.show_look(_shown.look)
	visitor_view.come()
	_bubble.show()
	SoundPlayer.play(Sounds.VISITOR_ARRIVES)
	refresh()
	for thing: VillageThing in _loose.get_children():
		if thing.has_meta(&"is_new"):
			_drop(thing)


func _on_given_to_person(thing: VillageThing) -> void:
	if thing == _paper:
		session.turn_away()
		SoundPlayer.play(Sounds.STALL_PACKED)
	elif not session.hand_over(thing.get_meta(&"order")):
		visitor_view.talk()
		SoundPlayer.play(Sounds.OFFER_WRONG)
	else:
		SoundPlayer.play(Sounds.COINS_EARNED)


func _on_sign_picked() -> void:
	if session.can_close():
		session.close_shop()
		SoundPlayer.play(Sounds.STALL_PACKED)


func _lay_out_visitor() -> void:
	if session.is_collecting():
		return
	var order := session.visitor
	_paper = _build_paper(order, PAPER_AT)
	_paper.hint = "Their paper. Put it on the cord, or give it back."
	_paper.can_be_held = true
	_paper.targets = [_cord, _person]
	_paper.set_meta(&"is_new", true)
	if order.brings_item:
		var item := _add_loose(order.goods.icon, ITEM_AT)
		item.hint = order.goods.display_name
		item.set_meta(&"is_new", true)


func _build_paper(order: ShopOrder, at: Vector2) -> VillageThing:
	var out := _add_loose(
		art.paper_garrison if order.is_from_garrison() else art.paper_villager, at
	)
	out.rotation = PAPER_TILT
	write_on(out, order.person_name, Rect2(28, 12, 190, 44), 30)
	var group := "Garrison" if order.is_from_garrison() else "Villager"
	write_on(out, group, Rect2(206, 12, 140, 44), 24)
	var lines: PackedStringArray = [
		order.goods.display_name, order.shape.display_name, "%d gold" % order.price
	]
	if not order.brings_item:
		lines.append("Needs one of yours")
	var wants := write_on(out, "\n".join(lines), Rect2(26, 76, 240, 176), 24)
	wants.add_theme_constant_override(&"line_spacing", 4)
	return out


func _lay_out_cord() -> void:
	var count := session.run.orders.size()
	for i in count:
		var order := session.run.orders[i]
		var at := SLIP_FIRST + SLIP_STEP * i
		at.y += CORD_SAG * sin(PI * (i + 0.5) / VillageSession.MOST_ORDERS)
		var thing := _add_loose(
			art.slip_garrison if order.is_from_garrison() else art.slip_villager, at
		)
		thing.has_hint_above = false
		var icon := TextureRect.new()
		icon.texture = order.goods.icon
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.position = Vector2(28, 42)
		icon.size = Vector2(74, 62)
		thing.add_child(icon)
		var what := "Ready" if order.is_finished() else order.shape.display_name
		write_on(thing, what, Rect2(8, 100, 113, 62), 17)
		thing.hint = _hint_for(order)
		if not order.is_finished():
			thing.picked.connect(wants_to_enchant.emit.bind(order))


func _hint_for(order: ShopOrder) -> String:
	if order.is_finished():
		return "%s: done. Give it to %s." % [order.describe(), order.person_name]
	if not session.bench.has_item_for(order):
		return (
			"%s for %s. You need %s from the smith first."
			% [order.describe(), order.person_name, order.goods.counted(1)]
		)
	return "%s for %s. Click to enchant it." % [order.describe(), order.person_name]


func _lay_out_ready() -> void:
	var place := 0
	for order in session.run.orders:
		if not order.is_finished():
			continue
		var thing := _add_loose(order.goods.icon, READY_FIRST + READY_STEP * place, READY_SCALE)
		thing.hint = "%s for %s" % [order.describe(), order.person_name]
		thing.set_meta(&"order", order)
		thing.can_be_held = session.is_collecting()
		thing.targets = [_person]
		thing.add_glow(order.shape.colour)
		place += 1


func _build_page() -> void:
	var shade := ColorRect.new()
	shade.color = Color(CandlelitStyles.NIGHT, 0.55)
	shade.size = PAINTED
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_front.add_child(shade)
	page = VillageThing.new()
	page.show_texture(art.paper_villager, PAGE_SCALE)
	page.position = (PAINTED - page.size) / 2.0
	page.hint = "Go outside"
	page.has_hint_above = false
	page.picked.connect(went_out.emit)
	_front.add_child(page)
	write_on(page, "The end of day %d" % session.run.day, Rect2(50, 20, 640, 90), 46)
	var notes := write_on(page, _page_text(), Rect2(70, 140, 480, 300), 27)
	notes.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	write_on(
		page, "Click to go outside", Rect2(70, 450, 480, 60), 24, Color(CandlelitStyles.INK, 0.7)
	)


func _page_text() -> String:
	var notes := session.run.today
	var lines: PackedStringArray = [
		"Handed over: %d, for %d gold" % [notes.handed_over, notes.earned],
		"Turned away: %d" % notes.turned_away,
	]
	if not session.run.orders.is_empty():
		lines.append("Still on the cord: %d" % session.run.orders.size())
	if notes.rules_broken > 0:
		lines.append("Took %d that broke a rule: −%d gold" % [notes.rules_broken, notes.fines])
	if notes.missed > 0:
		lines.append("Turned away %d that you could have taken" % notes.missed)
	if notes.rules_broken == 0 and notes.missed == 0:
		lines.append("No mistakes")
	return "\n".join(lines)


## Whether somebody is still coming today
func _is_open() -> bool:
	return session.is_shop_open() and not session.can_close()


func _refresh_sign() -> void:
	for child in _sign.get_children():
		if child is Label:
			child.queue_free()
	write_on(_sign, "Open" if _is_open() else "Close", Rect2(10, 62, 198, 96), 40, Color.WHITE)
	if session.can_close():
		_sign.hint = "Close the shop for today"
	elif not session.run.queue.is_empty():
		_sign.hint = "%d still to come today" % session.run.queue.size()
	else:
		_sign.hint = "Somebody is coming to collect"


func _build_jars() -> void:
	for at in JARS:
		var jar := add_thing(art.jars[0].levels[0], at)
		_jars.append(jar)
		_jar_notes.append(
			write_on(jar, "", Rect2(0, 48, jar.size.x, 46), 32, CandlelitStyles.CREAM)
		)
		_jar_notes[-1].add_theme_constant_override(&"outline_size", 10)
		_jar_notes[-1].add_theme_color_override(&"font_outline_color", CandlelitStyles.INK)


func _refresh_jars() -> void:
	var reagents := session.bench.reagents()
	for i in _jars.size():
		_jars[i].visible = i < reagents.size()
		if i >= reagents.size():
			continue
		var count := session.bench.reagent_count(reagents[i])
		var level := 0
		for step in JAR_LEVELS.size():
			if count >= JAR_LEVELS[step]:
				level = step
		for jar in art.jars:
			if jar.reagent == reagents[i]:
				_jars[i].show_texture(jar.levels[level])
		_jars[i].hint = "%s. %s" % [reagents[i].display_name, reagents[i].summary]
		_jar_notes[i].text = str(count)


func _add_target(area: Rect2) -> VillageThing:
	var out := VillageThing.new()
	out.position = area.position
	out.size = area.size
	out.is_target_only = true
	add_child(out)
	return out


func _add_loose(texture: Texture2D, stands_at: Vector2, by: float = 1.0) -> VillageThing:
	var out := VillageThing.new()
	out.show_texture(texture, by)
	out.stand_at(stands_at)
	_loose.add_child(out)
	return out


func _drop(thing: VillageThing) -> void:
	var home := thing.position
	thing.position = home + DROP_FROM
	thing.modulate.a = 0.0
	var moving := thing.create_tween().set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	moving.tween_interval(VisitorView.COME_SECONDS * 0.7)
	moving.tween_property(thing, ^"position", home, DROP_SECONDS)
	moving.parallel().tween_property(thing, ^"modulate:a", 1.0, DROP_SECONDS / 2.0)
