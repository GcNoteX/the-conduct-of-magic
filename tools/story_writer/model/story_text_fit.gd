@tool
class_name StoryTextFit
extends RefCounted

## Works out how much room words take in the panels the player sees, so text that is too long is
## noticed while writing. The sizes here follow QuestPanel, TownPanel and StallScreen, and a test
## compares them with the real panels.

## How high a panel can be before it touches the edges of the screen
const MOST_PANEL_HEIGHT := 1000.0
## Room for words in a quest's panel, next to the portrait
const PANEL_WORDS_WIDTH := TownPanel.WIDTH - 300.0 - 30.0 - 72.0
const PANEL_EDGES := 48.0
const GAP := 12.0
## The words next to the icon and the button of something to hand over
const SLIP_WORDS_WIDTH := PANEL_WORDS_WIDTH - 72.0 - 200.0 - 36.0 - 32.0
const SLIP_EDGES := 16.0
const ICON_HEIGHT := 72.0
const BUTTON_HEIGHT := 60.0
const LEAVE_HEIGHT := 54.0
## Room for words on the parchment at the stall
const STALL_WIDTH := 1920.0 * 0.44 - 72.0
const STALL_HEIGHT := 1080.0 * 0.42 - 60.0
const STALL_GAP := 14.0
const SCREEN_BUTTON_WIDTH := 420.0


static func height_of(text: String, width: float, style: StringName) -> float:
	var theme := CandlelitStyles.THEME
	var font := theme.get_font(&"font", style)
	var size := theme.get_font_size(&"font_size", style)
	return font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, size).y


static func width_of(text: String, style: StringName) -> float:
	var theme := CandlelitStyles.THEME
	var font := theme.get_font(&"font", style)
	var size := theme.get_font_size(&"font_size", style)
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


## The height of a quest's panel while the person talks
static func step_height(quest: QuestDefinition, step: QuestStep) -> float:
	var out := _panel_start(quest) + _speech(step.words)
	for choice in step.choices:
		out += GAP
		if choice.wanted == null:
			out += BUTTON_HEIGHT
			continue
		var words := height_of(
			choice.wanted.describe() if _can_describe(choice.wanted) else "",
			SLIP_WORDS_WIDTH,
			CandlelitStyles.INK_LABEL
		)
		words += height_of(
			"You don’t have this yet", SLIP_WORDS_WIDTH, CandlelitStyles.INK_SOFT_LABEL
		)
		out += maxf(words, ICON_HEIGHT) + SLIP_EDGES
	return out


## The height of a quest's panel after an answer
static func outcome_height(quest: QuestDefinition, choice: QuestChoice) -> float:
	var out := _panel_start(quest) + _speech(choice.thanks) + GAP + BUTTON_HEIGHT
	if not choice.lore.is_empty():
		out += GAP + height_of(choice.lore, PANEL_WORDS_WIDTH, CandlelitStyles.INK_LABEL)
	if not choice.news.is_empty():
		out += GAP + SLIP_EDGES
		out += height_of(choice.news, PANEL_WORDS_WIDTH - 32.0, CandlelitStyles.INK_LABEL)
	if choice.pay > 0:
		out += height_of("You were given", PANEL_WORDS_WIDTH, CandlelitStyles.INK_SOFT_LABEL)
	return out


## The height of what a visitor says at the stall, with the buttons under it
static func stall_height(visitor: VisitorNeed, words: String) -> float:
	var title := visitor.person.display_name if visitor.person != null else "Name"
	return (
		height_of(title, STALL_WIDTH, CandlelitStyles.INK_HEADING_LABEL)
		+ height_of("Calling", STALL_WIDTH, CandlelitStyles.INK_SOFT_LABEL)
		+ height_of("“%s”" % words, STALL_WIDTH, CandlelitStyles.INK_LABEL)
		+ LEAVE_HEIGHT
		+ STALL_GAP * 3.0
	)


static func _can_describe(wanted: WantedGoods) -> bool:
	return wanted.goods == null or not wanted.goods.display_name.is_empty()


static func _speech(words: String) -> float:
	return GAP + height_of("“%s”" % words, PANEL_WORDS_WIDTH, CandlelitStyles.INK_LABEL)


static func _panel_start(quest: QuestDefinition) -> float:
	var title := height_of(quest.title, -1.0, CandlelitStyles.INK_HEADING_LABEL)
	return PANEL_EDGES + title + GAP * 2.0 + LEAVE_HEIGHT
