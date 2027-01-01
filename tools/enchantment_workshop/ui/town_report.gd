@tool
class_name TownReport
extends VBoxContainer

## Where an enchantment shows up in the game: who teaches it, what stalls pay for it, and who asks
## for it

signal worth_changed(worth: int)
## The Story tab, where quests are given something to teach, should open
signal story_asked

const HOW_TO_TEACH := (
	"A quest can teach it: in the Story tab, give one of its answers something to teach."
	+ " A place can too: click it on the Story tab’s map."
)
const MOST_WORTH := 500

## Only the editor has a Story tab to open
static var has_story_tab := false

var _library: WorkshopLibrary
var _rows: VBoxContainer
var _worth: SpinBox


func _init(library: WorkshopLibrary) -> void:
	_library = library


func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var row := WorkshopStyle.add_row(self)
	var label := CandlelitStyles.add_label(row, "Stalls pay this much more for it")
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_worth = SpinBox.new()
	_worth.max_value = MOST_WORTH
	_worth.suffix = "gold"
	_worth.custom_minimum_size.x = WorkshopStyle.px(150)
	_worth.value_changed.connect(func(value: float) -> void: worth_changed.emit(int(value)))
	row.add_child(_worth)
	_rows = WorkshopStyle.add_scroll(self, 6)


func refresh(item: WorkshopItem, wishes: Array[TownWish], study: ContentStudy) -> void:
	_worth.set_value_no_signal(item.worth)
	_worth.tooltip_text = _others()
	CandlelitStyles.clear(_rows)
	_add_heading("Learned")
	var lessons := TownUses.lessons(_library.town, item.saved as EnchantmentShape)
	if lessons.is_empty():
		WorkshopStyle.add_small(_rows, "Nowhere yet.")
	for lesson in lessons:
		WorkshopStyle.add_small(_rows, lesson, CandlelitStyles.CREAM)
	WorkshopStyle.add_small(_rows, HOW_TO_TEACH)
	if has_story_tab:
		var row := WorkshopStyle.add_row(_rows)
		CandlelitStyles.add_button(row, "Open the Story tab", story_asked.emit)
	_add_heading("Asked for")
	var count := 0
	for wish in wishes:
		if item.is_new() or not wish.wants(item.draft.id):
			continue
		count += 1
		var broken: bool = study != null and not study.wishes.get(wish.key(), true)
		var text := PlainWords.sentence("%s, %s: %s" % [wish.who, wish.where, wish.describe()])
		if broken:
			text += ". Can’t be made now"
		WorkshopStyle.add_small(_rows, text, WorkshopStyle.BAD if broken else CandlelitStyles.CREAM)
	if count == 0:
		WorkshopStyle.add_small(_rows, "Nobody yet.")


func _add_heading(text: String) -> void:
	var out := CandlelitStyles.add_label(_rows, text)
	out.add_theme_color_override("font_color", CandlelitStyles.GOLD)


func _others() -> String:
	var lines: PackedStringArray = []
	for other in _library.of_kind(WorkshopItem.Kind.ENCHANTMENT):
		lines.append("%s: %d gold" % [other.title(), other.worth])
	return "\n".join(lines)
