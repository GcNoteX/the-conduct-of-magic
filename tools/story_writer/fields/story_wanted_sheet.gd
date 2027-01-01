@tool
class_name StoryWantedSheet
extends VBoxContainer

## Sets what somebody asks for: an exact item or any of some kinds, how many, and what has to be
## on it. It says all the time what the player will read and whether it can be made.

const TILE := Vector2(118, 104)
const PICTURE := Vector2(56, 56)
const HEAT_NAMES: Dictionary[EnchantingWish.Heat, String] = {
	EnchantingWish.Heat.ANY: "Heated or not",
	EnchantingWish.Heat.HEATED: "Has to be Heated",
	EnchantingWish.Heat.NOT_HEATED: "Must not be Heated",
}

var _desk: StoryDesk
var _thing: Resource
var _property: StringName
var _title: String
## Whether asking for nothing makes sense: a quest's answer can, a visitor can't
var _can_be_nothing: bool
## What is being put together. It goes into the story as one change, on “Done”.
var _draft: WantedGoods
var _body: VBoxContainer
var _verdict: Label
var _reads: Label


func _init(desk: StoryDesk, thing: Resource, field: StoryField) -> void:
	_desk = desk
	_thing = thing
	_property = field.property
	_title = field.label
	_can_be_nothing = thing is QuestChoice
	var now: WantedGoods = thing.get(field.property)
	_draft = StoryMaker.copy_of(now, true) if now != null else WantedGoods.new()


func _ready() -> void:
	custom_minimum_size = Vector2(920, 0)
	add_theme_constant_override("separation", 12)
	StoryLook.label(self, _title, CandlelitStyles.INK_HEADING_LABEL)
	var scroll := StoryLook.scroll(self)
	scroll.custom_minimum_size.y = StoryPicker.height_for(self)
	_body = StoryLook.box(scroll, 10) as VBoxContainer
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_reads = CandlelitStyles.add_text(self, "", CandlelitStyles.INK_LABEL)
	_verdict = CandlelitStyles.add_text(self, "", StoryLook.SMALL_INK_LABEL)
	var row := StoryLook.box(self, 10, true)
	if _can_be_nothing:
		StoryLook.button(row, "They want nothing", _finish.bind(null))
	StoryLook.gap(row)
	StoryLook.button(row, "Never mind", _desk.close_sheet)
	StoryLook.button(row, "Done", func() -> void: _finish(_draft), CandlelitStyles.GOLD_BUTTON)
	_fill()


func _fill() -> void:
	CandlelitStyles.clear(_body)
	StoryLook.label(_body, "Any of these kinds of item. None picked means anything will do.")
	var kinds := HFlowContainer.new()
	_body.add_child(kinds)
	for kind: GoodsDefinition.Kind in GoodsDefinition.Kind.values():
		if kind != GoodsDefinition.Kind.NONE:
			var is_on := _draft.goods == null and kind in _draft.kinds
			var name: String = GoodsDefinition.KIND_NAMES[kind]
			_add_chip(kinds, name, is_on, _toggle_kind.bind(kind))
	StoryLook.label(_body, "Or exactly this")
	var goods := HFlowContainer.new()
	_body.add_child(goods)
	for item in _desk.world().goods:
		_add_tile(goods, item, _draft.goods == item, _pick_goods.bind(item))
	if _draft.goods != null and _draft.goods.stack > 1:
		_add_count()
	if _draft.goods == null or _draft.goods.essence != null:
		_add_enchanting()
	_show_verdict()


func _add_enchanting() -> void:
	StoryLook.label(_body, "With these enchantments on it")
	var shapes := HFlowContainer.new()
	_body.add_child(shapes)
	for shape in _desk.world().shapes:
		var is_on := _draft.wish != null and shape in _draft.wish.wanted
		_add_tile(shapes, shape, is_on, _toggle_shape.bind(shape))
	var is_enchanted := _draft.wish != null
	if not is_enchanted:
		return
	var heats := HFlowContainer.new()
	_body.add_child(heats)
	for heat in HEAT_NAMES:
		_add_chip(heats, HEAT_NAMES[heat], _draft.wish.heat == heat, _pick_heat.bind(heat))
	if _draft.goods == null:
		StoryLook.label(_body, "Made of")
		var essences := HFlowContainer.new()
		_body.add_child(essences)
		_add_chip(essences, "Anything", _draft.wish.essence == null, _pick_essence.bind(null))
		for essence in _desk.world().essences:
			var is_on := _draft.wish.essence == essence
			_add_chip(essences, essence.display_name, is_on, _pick_essence.bind(essence))


func _add_count() -> void:
	var row := StoryLook.box(_body, 8, true)
	StoryLook.label(row, "How many").size_flags_vertical = Control.SIZE_SHRINK_CENTER
	StoryLook.button(row, "−", _change_count.bind(-1), StoryLook.CHIP_BUTTON)
	StoryLook.label(row, str(_draft.count), CandlelitStyles.INK_LABEL)
	StoryLook.button(row, "+", _change_count.bind(1), StoryLook.CHIP_BUTTON)


func _show_verdict() -> void:
	if _draft.goods == null and _draft.wish == null:
		_reads.text = "Pick an item, an enchantment, or both."
		_verdict.text = ""
		return
	_reads.text = "The player reads: %s" % _draft.describe()
	var recipes := _desk.checker.recipes
	var problem := recipes.problem_with(_draft)
	var is_fine := problem.is_empty()
	_verdict.theme_type_variation = (
		StoryLook.SMALL_INK_LABEL if is_fine else StoryLook.WARNING_LABEL
	)
	_verdict.text = problem
	if is_fine and _draft.wish != null:
		_verdict.text = "It can be made, for example: %s." % recipes.describe_making(_draft)


func _add_chip(row: Node, text: String, is_on: bool, action: Callable) -> void:
	var chip := StoryLook.button(row, ("✓ " if is_on else "") + text, action, StoryLook.CHIP_BUTTON)
	chip.toggle_mode = true
	chip.set_pressed_no_signal(is_on)


func _add_tile(row: Node, thing: Resource, is_on: bool, action: Callable) -> void:
	var tile := StoryLook.button(row, "", action, StoryLook.CHIP_BUTTON)
	tile.custom_minimum_size = TILE
	tile.toggle_mode = true
	tile.set_pressed_no_signal(is_on)
	var box := StoryLook.box(tile, 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, 0, 4)
	var picture := Control.new()
	picture.custom_minimum_size = PICTURE
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(picture)
	StoryPicker.show_picture(picture, thing)
	var words := StoryLook.short_label(box, thing.get(&"display_name"), StoryLook.SMALL_INK_LABEL)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _toggle_kind(kind: GoodsDefinition.Kind) -> void:
	_draft.goods = null
	_draft.count = 1
	if kind in _draft.kinds:
		_draft.kinds.erase(kind)
	else:
		_draft.kinds.append(kind)
	_fill.call_deferred()


func _pick_goods(goods: GoodsDefinition) -> void:
	_draft.goods = null if _draft.goods == goods else goods
	_draft.kinds.clear()
	_draft.count = 1
	if goods.essence == null:
		_draft.wish = null
	elif _draft.wish != null:
		_draft.wish.essence = null
	_fill.call_deferred()


func _change_count(by: int) -> void:
	_draft.count = maxi(_draft.count + by, 1)
	_fill.call_deferred()


func _toggle_shape(shape: EnchantmentShape) -> void:
	if _draft.wish == null:
		_draft.wish = EnchantingWish.new()
	if shape in _draft.wish.wanted:
		_draft.wish.wanted.erase(shape)
		if _draft.wish.wanted.is_empty() and _can_be_nothing:
			_draft.wish = null
	else:
		_draft.wish.wanted.append(shape)
	if _draft.goods != null and _draft.goods.essence == null:
		_draft.goods = null
	_fill.call_deferred()


func _pick_heat(heat: EnchantingWish.Heat) -> void:
	_draft.wish.heat = heat
	_fill.call_deferred()


func _pick_essence(essence: EssenceDefinition) -> void:
	_draft.wish.essence = essence
	_fill.call_deferred()


func _finish(wanted: WantedGoods) -> void:
	_desk.close_sheet()
	if wanted != null and wanted.goods == null and wanted.wish == null and _can_be_nothing:
		wanted = null
	var now: WantedGoods = _thing.get(_property)
	if wanted != null and now != null:
		if StorySnapshot.text_of(wanted) == StorySnapshot.text_of(now):
			return
	_desk.document.set_value(_thing, _property, wanted, _title)
