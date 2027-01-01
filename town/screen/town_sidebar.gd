class_name TownSidebar
extends PanelContainer

## A drawer beside the map with everything: the time, gold, energy, quests, what people asked for
## at a stall, and the bag. TownScreen slides it in and out.

signal wants_to_close
signal wants_rest
signal wants_menu
signal wants_to_enchant(carried: CarriedGoods)
signal wants_to_visit(spot: MapSpot)
signal wants_story(quest: QuestDefinition)

const BAG_COLUMNS := 4
const TILE := 104.0

var session: TownSession

var _status: TownStatus
var _jobs: VBoxContainer
var _bag_title: Label
var _bag: GridContainer
var _item_row: HBoxContainer
var _picked: CarriedGoods


func _ready() -> void:
	var back := StyleBoxFlat.new()
	back.bg_color = CandlelitStyles.NIGHT
	back.set_content_margin_all(24)
	add_theme_stylebox_override("panel", back)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	add_child(box)
	_status = TownStatus.new()
	box.add_child(_status)
	CandlelitStyles.add_button(_status.top, "Save and leave", wants_menu.emit)
	CandlelitStyles.add_button(_status.top, "Close", wants_to_close.emit)
	CandlelitStyles.add_button(box, "Rest here", wants_rest.emit)
	CandlelitStyles.add_label(box, "Quests and requests", CandlelitStyles.HEADING_LABEL)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	_jobs = VBoxContainer.new()
	_jobs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_jobs)
	_bag_title = CandlelitStyles.add_label(box, "", CandlelitStyles.HEADING_LABEL)
	_bag = GridContainer.new()
	_bag.columns = BAG_COLUMNS
	box.add_child(_bag)
	_item_row = HBoxContainer.new()
	_item_row.custom_minimum_size.y = 52
	box.add_child(_item_row)


func show_session(new_session: TownSession) -> void:
	session = new_session
	_picked = null
	_status.show_session(session)
	refresh()


func pass_time(tick: float) -> void:
	_status.pass_time(tick)


func refresh() -> void:
	_status.refresh()
	_build_jobs()
	_build_bag()


func _build_jobs() -> void:
	CandlelitStyles.clear(_jobs)
	var quests := session.quests.met_quests()
	if quests.is_empty() and session.run.requests.is_empty():
		CandlelitStyles.add_text(
			_jobs,
			"Nothing yet. People with a “!” have something going on.",
			CandlelitStyles.SOFT_LABEL
		)
	var done: Array[QuestDefinition] = []
	for quest in quests:
		if session.quests.is_done(quest):
			done.append(quest)
			continue
		var text := "%s. %s" % [quest.title, session.quests.step_of(quest).task]
		if session.quests.is_ready(quest):
			text += " You’re ready."
		_add_job(text, quest.person, wants_to_visit.emit.bind(quest))
	for request in session.run.requests:
		var need := request.need
		var text := "%s, for the %s" % [need.wanted.describe(), _stall_name(request)]
		if session.run.bag.contents.any(need.wanted.is_met_by):
			text += ". You have one"
		_add_job(text, need.person, wants_to_visit.emit.bind(request.spot))
	for quest in done:
		_add_job("✓ %s" % quest.title, quest.person, wants_story.emit.bind(quest))


func _add_job(text: String, person: PersonDefinition, action: Callable) -> void:
	var button := CandlelitStyles.add_button(_jobs, text, action)
	button.icon = person.face
	button.add_theme_constant_override("icon_max_width", 52)
	button.add_theme_font_size_override("font_size", 18)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.custom_minimum_size.y = 64


func _stall_name(request: StallRequest) -> String:
	return request.spot.display_name.to_lower()


func _build_bag() -> void:
	var bag := session.run.bag
	_bag_title.text = "Bag, %d of %d slots" % [bag.used_slots(), TownBag.SLOTS]
	CandlelitStyles.clear(_bag)
	if _picked not in bag.contents:
		_picked = null
	for carried in bag.contents:
		_add_tile(carried)
	for i in TownBag.SLOTS - bag.used_slots():
		var empty := Panel.new()
		empty.custom_minimum_size = Vector2(TILE, TILE)
		empty.add_theme_stylebox_override("panel", get_theme_stylebox("disabled", "Button"))
		_bag.add_child(empty)
	_build_item_row()


## Big things show as one tile for each slot they take
func _add_tile(carried: CarriedGoods) -> void:
	for i in carried.goods.slots:
		var tile := CandlelitStyles.add_button(_bag, "", _pick.bind(carried))
		tile.custom_minimum_size = Vector2(TILE, TILE)
		tile.tooltip_text = carried.describe()
		var picture := CandlelitStyles.add_picture(tile, carried.goods.icon, Vector2.ZERO)
		picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, 0, 6)
		if i > 0:
			picture.modulate.a = 0.35
		if carried == _picked:
			tile.add_theme_stylebox_override("normal", tile.get_theme_stylebox("pressed"))
		var mark := "%d" % carried.count if carried.goods.stack > 1 else ""
		if carried.design != null:
			mark = "✦"
		var label := CandlelitStyles.add_label(tile, mark)
		label.add_theme_color_override("font_outline_color", CandlelitStyles.NIGHT)
		label.add_theme_constant_override("outline_size", 10)
		label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, 0, 10)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM


func _pick(carried: CarriedGoods) -> void:
	_picked = carried
	_build_bag()


func _build_item_row() -> void:
	CandlelitStyles.clear(_item_row)
	if _picked == null:
		var is_empty := session.run.bag.contents.is_empty()
		CandlelitStyles.add_label(
			_item_row,
			"Your bag is empty." if is_empty else "Click something in your bag to use it.",
			CandlelitStyles.SOFT_LABEL
		)
		return
	var title := CandlelitStyles.add_text(_item_row, _picked.describe(), CandlelitStyles.SOFT_LABEL)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if _picked.can_be_enchanted():
		CandlelitStyles.add_button(
			_item_row, "Enchant", wants_to_enchant.emit.bind(_picked), CandlelitStyles.GOLD_BUTTON
		)
	CandlelitStyles.add_button(_item_row, "Throw away", session.throw_away.bind(_picked))
