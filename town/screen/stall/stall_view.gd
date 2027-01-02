class_name StallView
extends Control

## One way to show a stay at a stall: what the visitor says, what the player can answer, and the
## goods to offer. StallScreen switches between them. What is said and what can be done is the
## same in all of them, and the rules are in StallSession.

const WAITING := "You wait for somebody to stop…"
const CLOSED := "Everybody has gone home. Come back in the morning."
const QUIET := "Nobody came by. You’ve seen everybody who passes at this hour. Others come %s."
## When the next people come by, by the part of the day it is
const OTHERS_COME: Dictionary[VisitorNeed.Part, String] = {
	VisitorNeed.Part.MORNING: "in the afternoon",
	VisitorNeed.Part.AFTERNOON: "in the evening",
	VisitorNeed.Part.EVENING: "in the morning",
}
const NOTHING_TO_SELL := (
	"You have nothing enchanted to sell. You can still hear what people need, and write it down"
	+ " for next time."
)
const PRICE_HINT := (
	"Worth this much to anybody. People add something for what suits them,\n"
	+ "and pay only half for an enchantment they didn’t ask for."
)
const LAID_OUT := "Your things are laid out. When somebody stops, listen, then offer them one."

## Where the edge of the table is in its painting, which is made for this shape of screen
const TABLE_EDGE := 0.704
const PAINTED_SHAPE := 16.0 / 9.0

var stall: StallSession
## Where the words are
var words: VBoxContainer


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func refresh() -> void:
	pass


## Where the visitor stands, as parts of the screen
func figure_area() -> Rect2:
	return _down_to_table(0.08, 0.10, 0.40)


## Where a height in the painting of the table is on this screen. A wide screen shows less of
## the painting, so the table is lower there.
func painted(height: float) -> float:
	var shape := size.x / size.y if size.y > 0.0 else PAINTED_SHAPE
	return 0.5 + (height - 0.5) * maxf(shape / PAINTED_SHAPE, 1.0)


func _down_to_table(left: float, top: float, width: float) -> Rect2:
	return Rect2(left, top, width, painted(TABLE_EDGE) + 0.056 - top)


## A size that grows with the size of the text
func _big(width: float) -> float:
	return roundf(width * maxf(Settings.get_text_scale(), 1.0))


## Room on the right that the button to leave has to stay out of
func right_margin() -> float:
	return 0.0


## The room that news has to stay out of: left, top, right and bottom
func news_margins() -> Vector4:
	return Vector4.ZERO


## Shows what came of an offer, with the picture where the offer was made
func show_offer(_carried: CarriedGoods, _is_bought: bool) -> void:
	pass


func offer(carried: CarriedGoods) -> void:
	if can_offer():
		var is_bought := stall.offer(carried)
		show_offer(carried, is_bought)


func can_offer() -> bool:
	return stall.phase == StallSession.Phase.TALKING


func title() -> String:
	return stall.visitor.person.display_name if stall.visitor != null else stall.spot.display_name


func calling() -> String:
	return stall.visitor.person.calling if stall.visitor != null else ""


func speech() -> String:
	if stall.visitor != null:
		return CandlelitStyles.spoken(stall.speech)
	if stall.phase == StallSession.Phase.WAITING:
		return WAITING
	if not stall.is_open():
		return CLOSED
	if stall.is_quiet:
		return QUIET % OTHERS_COME[StallSession.part_of(stall.session.run.minutes)]
	return NOTHING_TO_SELL if stall.wares().is_empty() else LAID_OUT


## What came of it, or nothing
func outcome() -> String:
	if stall.price_paid > 0:
		return "Sold for %d gold" % stall.price_paid
	if stall.visitor != null and stall.request != null:
		return "You wrote down: %s." % stall.visitor.wanted.describe()
	return ""


## Why it sold for that much, or nothing
func reason() -> String:
	return stall.price_reason


## What to say about something in a tooltip
func hint_for(carried: CarriedGoods) -> String:
	return "%s\n%s" % [carried.explain(), PRICE_HINT]


## Adds a button for each thing the player can answer. They wait a moment before they work, as
## the button before them may have been double clicked.
func add_replies(parent: Control, height: float, plain: StringName) -> void:
	if can_offer():
		_add_reply(parent, "I don’t have that", stall.say_no, plain, height)
		return
	if stall.can_write_down:
		_add_reply(parent, "Write it down", stall.write_down, plain, height)
	if stall.can_wait():
		var text := "Wait for somebody else" if stall.visitor != null else "Wait for somebody"
		_add_reply(parent, text, stall.wait, CandlelitStyles.GOLD_BUTTON, height)


static func price_text(session: TownSession, carried: CarriedGoods) -> String:
	return "Worth %d gold" % session.town.worth_of(carried)


func _add_reply(
	parent: Control, text: String, action: Callable, variation: StringName, height: float
) -> void:
	var button := CandlelitStyles.add_button(parent, text, PressGuard.wrap(action), variation)
	button.custom_minimum_size.y = height
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL


## Keeps a button as tall as what is in it, which a button doesn't do by itself
func _grow_with(button: Button, inside: Control, margin: float) -> void:
	var least := button.custom_minimum_size.y
	var fit := func() -> void:
		button.custom_minimum_size.y = maxf(
			least, inside.get_combined_minimum_size().y + margin * 2.0
		)
	inside.minimum_size_changed.connect(fit)
	fit.call()


## Puts something on a part of the screen, given as fractions of it
static func place(thing: Control, area: Rect2) -> void:
	thing.anchor_left = area.position.x
	thing.anchor_top = area.position.y
	thing.anchor_right = area.end.x
	thing.anchor_bottom = area.end.y
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		thing.set_offset(side, 0.0)
