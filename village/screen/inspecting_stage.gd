class_name InspectingStage
extends TableStage

## The inspecting desk. What somebody brought lies small on the ledge in front of them. Dragged
## onto the desk it opens and can be read, and dragged back it is small again. The item in the tray
## means doing the work, and handing it back means no. With the magnifying glass two things can be
## compared.

const WINDOW := Rect2(36, 84, 612, 750)
const LEDGE := Rect2(20, 850, 560, 216)
const DESK := Rect2(716, 8, 1196, 1064)
## Left of this things are small
const EDGE := 704.0
const LEDGE_GAP := 24.0
const FALL_SECONDS := 0.22
const SPEECH_AT := Vector2(176, 604)
const SPEECH_SCALE := 0.74
const SPEECH_SIZE := 40
const CANDLE_AT := Vector2(636, 1058)
const GLASS_AT := Vector2(790, 1060)
const BACK_AT := Vector2(1000, 1006)
const BACK_SCALE := 0.8
const TRAY := Rect2(1560, 850, 340, 202)
const TRAY_WORDS := Rect2(14, 52, 312, 50)
const TRAY_PRICE := Rect2(14, 100, 312, 50)
const TRAY_WORDS_SIZE := 31
const SHADE := 0.45
# The card
const CARD_OPENS_AT := Vector2(1390, 60)
const PHOTO := Rect2(36, 37, 152, 224)
const PHOTO_MARGIN := 10.0
const NAME := Rect2(222, 48, 236, 54)
const GROUP := Rect2(212, 106, 252, 52)
const GROUP_WORDS := Rect2(222, 109, 236, 50)
# The item
const ITEM_OPENS_AT := Vector2(1000, 560)
const ITEM_SIZE := 320.0
const ITEM_SMALL := 130.0
const ITEM_NAME_ROOM := 46.0
# The rulebook
const BOOK_OPENS_AT := Vector2(724, 40)
const PAGES: Array[Rect2] = [Rect2(42, 48, 272, 340), Rect2(372, 48, 272, 340)]
const PAGE_MARGIN := 10.0
const RULE_SIZE := 27
const HEADING_SIZE := 34
const HEADING_ROOM := 62.0
const CORNERS: Array[Rect2] = [Rect2(36, 384, 64, 54), Rect2(594, 384, 64, 54)]
const ARROW := 13.0
const PAPER_DETAIL := 1.0 / 3.0

const LINE_WIDTH := 6.0

var visitor: ShopOrder
var is_comparing := false

var _book: DeskThing
var _card: DeskThing
var _item: DeskThing
var _tray: VillageThing
var _price: Label
var _glass: VillageThing
## Over the person, for handing things back
var _window: VillageThing
## Where what is being dragged would go: the tray, the person or nothing
var _target: VillageThing
var _candle: VillageThing
var _shade := ColorRect.new()
var _papers := Control.new()
## Over everything: the line between two things, and what was found
var _marks := Control.new()
var _spread := 0
var _chosen: Array[FactSpot] = []
var _speech_spot: FactSpot
## What is being dragged, and where it is held
var _held: DeskThing
var _grip := Vector2.ZERO


func _init(new_art: ShopArt) -> void:
	super(new_art)
	_shade.color = Color(CandlelitStyles.NIGHT, SHADE)
	_shade.size = PAINTED
	_shade.hide()
	for layer: Control in [_shade, _bubble, _papers, _marks]:
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if layer.get_parent() == self:
			move_child(layer, -1)
		else:
			add_child(layer)
	_marks.draw.connect(_draw_line)
	_bubble.position = SPEECH_AT
	_bubble.scale = Vector2.ONE * SPEECH_SCALE
	_speech.add_theme_font_size_override(&"font_size", SPEECH_SIZE)
	_speech_spot = FactSpot.new(OrderRule.Fact.ENCHANTMENT, WORDS.grow_individual(-14, 0, -4, 0))
	_speech_spot.picked.connect(_choose.bind(_speech_spot))
	_bubble.add_child(_speech_spot)
	_build_table()


func open(new_session: VillageSession, new_visitor: ShopOrder) -> void:
	show_session(new_session)
	visitor = new_visitor
	_person.show_look(visitor.look)
	_fit_person()
	_person.come()
	_say(visitor.words)
	compare(false)
	for paper: DeskThing in [_card, _item]:
		if paper != null:
			paper.queue_free()
			_papers.remove_child(paper)
	_item = null
	if _book == null:
		_build_book()
	_card = _add_paper(_small_card(), _large_card(), CARD_OPENS_AT, "Their card")
	if not visitor.is_taken and session.bench.has_item_for(visitor):
		_item = _add_paper(_small_item(), _large_item(), ITEM_OPENS_AT, visitor.goods.display_name)
	_hand_over_papers()
	refresh()


func refresh() -> void:
	super()
	if visitor == null:
		return
	_candle.show_texture(VillageScreen.candle_for(art, session.patience_left(visitor)))
	_candle.stand_at(CANDLE_AT)
	var why_not := session.why_not(visitor)
	_tray.hint = why_not if not why_not.is_empty() else "Put the item here to do it"
	_price.text = "%d gold" % visitor.price
	_tray.is_enabled = not visitor.is_taken


func things() -> Array[VillageThing]:
	var all := super()
	if is_comparing:
		return all.filter(
			func(t: VillageThing) -> bool:
				return t is FactSpot or t == _glass or _book.large.is_ancestor_of(t)
		)
	return all


# Dragging


func grab(thing: VillageThing, at: Vector2) -> void:
	_held = thing as DeskThing
	_grip = at - _held.position
	_papers.move_child(_held, -1)
	_held.show_hint(false)


func drag_to(at: Vector2) -> void:
	if _held == null:
		return
	at = at.clamp(Vector2.ZERO, PAINTED)
	if (at.x > EDGE) != _held.is_open:
		var held_at := _grip / _held.size
		_held.lay(not _held.is_open)
		_grip = held_at * _held.size
		SoundPlayer.play(Sounds.PANEL_OPEN if _held.is_open else Sounds.PANEL_CLOSE)
	_held.position = at - _grip
	_point_at(_target_at(at))


func drop(at: Vector2) -> void:
	var paper := _held
	_held = null
	if paper == null:
		return
	var target := _target_at(at, paper)
	_point_at(null)
	if target == _window:
		session.turn_away(visitor)
		left.emit()
	elif target == _tray and _do_it():
		return
	elif paper.is_open:
		var most := DESK.end - paper.size
		paper.position = paper.position.clamp(DESK.position, most.max(DESK.position))
	else:
		_fall(paper)


func _target_at(at: Vector2, paper: DeskThing = _held) -> VillageThing:
	if paper == _item and TRAY.has_point(at):
		return _tray
	if WINDOW.has_point(at) and _is_all_they_brought(paper):
		return _window
	return null


## Shows what letting go here would do
func _point_at(target: VillageThing) -> void:
	if target == _target:
		return
	if _target != null:
		_target.hover(false)
	_target = target
	_person.modulate = VillageThing.HOVER_LIGHT if target == _window else Color.WHITE
	if target != null:
		target.hover(true)


## Giving this back means no
func _is_all_they_brought(paper: DeskThing) -> bool:
	return not visitor.is_taken and (paper == _item or (_item == null and paper == _card))


## Small things drop onto the ledge
func _fall(paper: DeskThing) -> void:
	var x := clampf(paper.position.x, LEDGE.position.x, LEDGE.end.x - paper.size.x)
	var falling := paper.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	falling.tween_property(paper, ^"position", Vector2(x, LEDGE.end.y - paper.size.y), FALL_SECONDS)


## Picked without dragging: opens on the desk, or goes back to the ledge
func _on_paper_picked(paper: DeskThing, opens_at: Vector2) -> void:
	if is_comparing:
		return
	_papers.move_child(paper, -1)
	if paper.is_open:
		return
	paper.lay(true)
	paper.position = opens_at
	SoundPlayer.play(Sounds.PANEL_OPEN)


## Returns whether the player can
func _do_it() -> bool:
	var can := session.take(visitor)
	SoundPlayer.play(Sounds.STALL_PACKED if can else Sounds.OFFER_WRONG)
	if can:
		left.emit()
	elif not visitor.is_taken:
		session.announced.emit(session.why_not(visitor))
	return can


## The visitor lays everything on the ledge, next to each other
func _hand_over_papers() -> void:
	var x := LEDGE.position.x
	for paper: DeskThing in [_book, _card, _item]:
		if paper == null or paper.is_open:
			continue
		paper.position = Vector2(x, LEDGE.position.y - paper.size.y)
		_fall(paper)
		x += paper.size.x + LEDGE_GAP


# Comparing


func compare(is_on: bool) -> void:
	is_comparing = is_on
	_shade.visible = is_on
	_chosen.clear()
	_clear_finding()
	_glass.hint = "Stop comparing" if is_on else "Compare two things"
	for spot in _spots(self):
		spot.show_frame(is_on)
	for paper in _papers.get_children():
		paper.can_be_dragged = not is_on


func _choose(spot: FactSpot) -> void:
	if _chosen.size() == 2 or spot in _chosen:
		for each in _chosen:
			each.is_chosen = false
		_chosen.clear()
		_clear_finding()
	spot.is_chosen = true
	_chosen.append(spot)
	if _chosen.size() == 2:
		_show_finding()
	else:
		SoundPlayer.play(Sounds.BUTTON_PRESS)


func _show_finding() -> void:
	var page := maxi(_chosen[0].page, _chosen[1].page)
	var finding := session.village.find_contradiction(
		visitor, _chosen[0].fact, _chosen[1].fact, page
	)
	SoundPlayer.play(Sounds.OFFER_WRONG if not finding.is_empty() else Sounds.BUTTON_PRESS)
	var slip := PanelContainer.new()
	slip.theme_type_variation = CandlelitStyles.SLIP_PANEL
	slip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	CandlelitStyles.add_label(
		slip,
		finding if not finding.is_empty() else "Nothing wrong here.",
		CandlelitStyles.INK_LABEL
	)
	_marks.add_child(slip)
	slip.reset_size()
	slip.position = (_middle_of(_chosen[0]) + _middle_of(_chosen[1]) - slip.size) / 2.0
	slip.position = slip.position.clamp(Vector2.ZERO, PAINTED - slip.size)
	_marks.queue_redraw()


func _clear_finding() -> void:
	CandlelitStyles.clear(_marks)
	_marks.queue_redraw()


func _draw_line() -> void:
	if _chosen.size() == 2:
		_marks.draw_line(
			_middle_of(_chosen[0]), _middle_of(_chosen[1]), FactSpot.CHOSEN_COLOUR, LINE_WIDTH, true
		)


func _middle_of(spot: FactSpot) -> Vector2:
	var to_here := get_global_transform_with_canvas().affine_inverse()
	return to_here * (spot.get_global_transform_with_canvas() * (spot.size / 2.0))


func _spots(from: Node) -> Array[FactSpot]:
	var out: Array[FactSpot] = []
	for child in from.get_children():
		if child is FactSpot:
			out.append(child)
		out.append_array(_spots(child))
	return out


func _add_spot(on: Control, fact: OrderRule.Fact, area: Rect2, page: int = -1) -> void:
	var spot := FactSpot.new(fact, area, page)
	spot.picked.connect(_choose.bind(spot))
	on.add_child(spot)


# What lies there


func _build_table() -> void:
	_tray = VillageThing.new()
	_tray.show_texture(art.mat, TRAY.size.x / art.mat.get_width())
	_tray.position = TRAY.position
	_tray.picked.connect(_do_it)
	outline(write_on(_tray, "To enchant", TRAY_WORDS, TRAY_WORDS_SIZE, CandlelitStyles.CREAM))
	_price = write_on(_tray, "", TRAY_PRICE, TRAY_WORDS_SIZE, CandlelitStyles.BRIGHT_GOLD)
	outline(_price)
	_table.add_child(_tray)
	_candle = VillageThing.new()
	_table.add_child(_candle)
	_window = VillageThing.new()
	_window.position = WINDOW.position
	_window.size = WINDOW.size
	_window.is_enabled = false
	_window.has_hint_above = false
	_window.hint = "Hand it back to say no"
	_table.add_child(_window)
	_glass = add_thing(art.glass, GLASS_AT, PAPER_DETAIL)
	_glass.picked.connect(func() -> void: compare(not is_comparing))
	# Over the shade, as it is needed while everything else is dark
	move_child(_glass, _bubble.get_index())
	var back := _lay(art.plaque_back, BACK_AT, BACK_SCALE)
	write_on(
		back, "Back", Rect2(PLAQUE.position * BACK_SCALE, PLAQUE.size * BACK_SCALE), 31, Color.WHITE
	)
	back.hint = "Back to the shop. They keep waiting."
	back.picked.connect(left.emit)


func _add_paper(small: Control, large: Control, opens_at: Vector2, paper_name: String) -> DeskThing:
	var out := DeskThing.new(small, large)
	out.hint = paper_name
	out.picked.connect(_on_paper_picked.bind(out, opens_at))
	_papers.add_child(out)
	return out


func _picture(texture: Texture2D, by: float) -> TextureRect:
	var out := TextureRect.new()
	out.texture = texture
	out.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	out.size = texture.get_size() * by
	return out


func _small_card() -> Control:
	return _picture(
		art.small_card_garrison if visitor.is_from_garrison() else art.small_card_villager, 0.62
	)


func _large_card() -> Control:
	var is_garrison := visitor.is_from_garrison()
	var card := _picture(art.card_garrison if is_garrison else art.card_villager, 1.0)
	var head := _picture(visitor.look.head.drawing(visitor.look.skin, visitor.look.hair), 1.0)
	head.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.position = PHOTO.position + Vector2.ONE * PHOTO_MARGIN
	head.size = PHOTO.size - Vector2.ONE * PHOTO_MARGIN * 2.0
	card.add_child(head)
	_write_left(card, visitor.person_name, NAME, 38)
	_write_left(card, "Garrison" if is_garrison else "Villager", GROUP_WORDS, 29)
	_add_spot(card, OrderRule.Fact.GROUP, GROUP)
	return card


func _small_item() -> Control:
	var icon := visitor.goods.icon
	return _picture(icon, ITEM_SMALL / maxf(icon.get_width(), icon.get_height()))


func _large_item() -> Control:
	var icon := visitor.goods.icon
	var out := Control.new()
	var picture := _picture(icon, ITEM_SIZE / maxf(icon.get_width(), icon.get_height()))
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	out.size = Vector2(ITEM_SIZE, picture.size.y + ITEM_NAME_ROOM)
	picture.position.x = (ITEM_SIZE - picture.size.x) / 2.0
	out.add_child(picture)
	var text := visitor.goods.display_name
	if not visitor.brings_item:
		text += ", from your shelf"
	var words := Rect2(0, picture.size.y, ITEM_SIZE, ITEM_NAME_ROOM)
	outline(write_on(out, text, words, 30, CandlelitStyles.CREAM))
	_add_spot(out, OrderRule.Fact.ITEM, Rect2(Vector2.ZERO, out.size))
	return out


func _build_book() -> void:
	var small := _picture(art.small_rulebook, PAPER_DETAIL)
	_book = _add_paper(small, _picture(art.rulebook, 1.0), BOOK_OPENS_AT, "The rulebook")
	_turn_to(0)


## Opens the rulebook at two other pages
func _turn_to(spread: int) -> void:
	_spread = spread
	_chosen.clear()
	_clear_finding()
	CandlelitStyles.clear(_book.large)
	var pages := session.village.rulebook_pages
	for i in PAGES.size():
		var page := spread * PAGES.size() + i
		if page < pages.size():
			_write_page(pages[page], PAGES[i], page)
	if spread > 0:
		_add_corner(CORNERS[0], -1)
	if (spread + 1) * PAGES.size() < pages.size():
		_add_corner(CORNERS[1], 1)
	for spot in _spots(_book.large):
		spot.show_frame(is_comparing)


func _write_page(text: String, area: Rect2, page: int) -> void:
	_write_left(
		_book.large,
		text.get_slice("\n", 0),
		Rect2(area.position, Vector2(area.size.x, HEADING_ROOM)),
		HEADING_SIZE
	)
	var rules := area.grow_side(SIDE_TOP, -HEADING_ROOM)
	_write_left(_book.large, text.substr(text.find("\n") + 1), rules, RULE_SIZE)
	_add_spot(_book.large, OrderRule.Fact.RULE, area.grow(PAGE_MARGIN), page)


func _add_corner(area: Rect2, step: int) -> void:
	var out := VillageThing.new()
	out.position = area.position
	out.size = area.size
	out.hint = "Next page" if step > 0 else "Page before"
	var arrow := Polygon2D.new()
	arrow.color = CandlelitStyles.INK
	arrow.polygon = [Vector2(-step, -1), Vector2(step, 0), Vector2(-step, 1)].map(
		func(p: Vector2) -> Vector2: return area.size / 2.0 + p * ARROW
	)
	out.add_child(arrow)
	out.picked.connect(_on_page_turned.bind(step))
	_book.large.add_child(out)


func _on_page_turned(step: int) -> void:
	_turn_to(_spread + step)
	SoundPlayer.play(Sounds.PANEL_OPEN)


func _write_left(on: Control, text: String, area: Rect2, font_size: int) -> void:
	var out := write_on(on, text, area, font_size)
	out.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	out.vertical_alignment = VERTICAL_ALIGNMENT_TOP
