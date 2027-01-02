@tool
class_name StoryStallSheet
extends VBoxContainer

## A visitor at the real stall, as the player sees them, with something that will do and something
## that won't laid out on the table

const TABLE := "res://town/art/stall_table.webp"
const SCREEN := Vector2(1920, 1080)

var _desk: StoryDesk
var _visitor: VisitorNeed
var _stall: StallScreen
var _holder: Control


func _init(desk: StoryDesk, visitor: VisitorNeed) -> void:
	_desk = desk
	_visitor = visitor


func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 10)
	var top := StoryLook.box(self, 8, true)
	StoryLook.label(top, "As the player sees it", CandlelitStyles.INK_HEADING_LABEL)
	StoryLook.gap(top)
	StoryLook.button(top, "Start over", _start, CandlelitStyles.INK_BUTTON)
	StoryLook.button(top, "Close", _desk.close_sheet, CandlelitStyles.LEAVE_BUTTON)
	_holder = Control.new()
	_holder.theme = StoryLook.game_theme()
	_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_holder.clip_contents = true
	_holder.resized.connect(_fit)
	add_child(_holder)
	_start()


func _start() -> void:
	CandlelitStyles.clear(_holder)
	_stall = null
	var problem := _missing()
	if not problem.is_empty():
		var words := CandlelitStyles.add_text(
			_holder, "Before it can be played: %s" % problem, CandlelitStyles.INK_LABEL
		)
		words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		return
	var trial := StoryTrial.new(_desk.world(), _visitor)
	_add_wrong_thing(trial)
	_stall = StallScreen.new()
	_stall.table = load(TABLE)
	_holder.add_child(_stall)
	_stall.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_stall.size = SCREEN
	var stalls := _desk.world().stalls_of(_visitor)
	var spot := stalls[0] if not stalls.is_empty() else _desk.world().town.stalls[0]
	_stall.open(trial.session, spot)
	_stall.packed_up.connect(_desk.close_sheet)
	var stay := _stall.stall
	stay.visitor = _visitor
	stay.phase = StallSession.Phase.TALKING
	stay.tries_left = StallSession.TRIES
	stay.speech = _visitor.words
	stay.changed.emit()
	_fit()


func _missing() -> String:
	if _visitor.person == null:
		return "pick who comes by."
	if _visitor.wanted == null or _visitor.wanted.wish == null:
		return "say which enchantment they want."
	return ""


## The same item with another enchantment, to hear the hint
func _add_wrong_thing(trial: StoryTrial) -> void:
	for shape in _desk.world().shapes:
		if shape in _visitor.wanted.wish.wanted:
			continue
		var other := StoryMaker.copy_of(_visitor.wanted) as WantedGoods
		other.wish = EnchantingWish.new()
		other.wish.wanted = [shape]
		var example := StoryRecipes.new(_desk.world()).example_of(other)
		if example != null:
			trial.session.run.bag.contents.append(example)
			return


func _fit() -> void:
	if _stall == null:
		return
	var fit := minf(_holder.size.x / SCREEN.x, _holder.size.y / SCREEN.y)
	_stall.size = SCREEN
	_stall.scale = Vector2.ONE * fit
	_stall.position = (_holder.size - SCREEN * fit) / 2.0
