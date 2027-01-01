@tool
class_name StoryLook
extends RefCounted

## How the story tool looks: the game's candlelit colours with smaller type, calm text fields that
## look like writing on paper, and small building blocks the pages share

const PROJECT_THEME := "res://ui/main_theme.tres"
const TEXT_SIZE := 18
const SMALL_SIZE := 15
const HEADING_SIZE := 24
const STEP_SIZE := 21
## Names of the type variations made here
const PAGE_PANEL := &"StoryPagePanel"
const CARD_PANEL := &"StoryCardPanel"
const SIDE_PANEL := &"StorySidePanel"
const QUIET_BUTTON := &"StoryQuietButton"
const CHIP_BUTTON := &"StoryChipButton"
const ROW_BUTTON := &"StoryRowButton"
const TAB_BUTTON := &"StoryTabButton"
## A chip on the dark side of the screen
const DARK_CHIP_BUTTON := &"StoryDarkChipButton"
## A heading whose numbers are easy to read
const STEP_LABEL := &"StoryStepLabel"
const SMALL_INK_LABEL := &"StorySmallInkLabel"
const WARNING_LABEL := &"StoryWarningLabel"
## Something to look at that isn't wrong yet
const NOTE_LABEL := &"StoryNoteLabel"

const PAPER := Color("efdcb2")
const PAPER_CARD := Color("f8ecd0")
const PAPER_FIELD := Color("fffaf0")
const PAPER_EDGE := Color("c9ac78")
const SOFT_INK := Color("6a4f30")
const FAINT_INK := Color("6a4f30", 0.62)
const ACCENT := Color("8a4b12")
const ALARM := Color("a8311e")
const SIDE := Color("1a1029")
const SIDE_ROW := Color("2c1b43")
const SELECTED := Color("3d2860")


## The candlelit theme as the game shows it, with every gap filled in. Without that the editor's
## own theme would show through.
static func game_theme() -> Theme:
	var out := Theme.new()
	out.merge_with(ThemeDB.get_default_theme())
	out.merge_with(load(PROJECT_THEME))
	out.merge_with(CandlelitStyles.THEME)
	out.default_font = CandlelitStyles.THEME.default_font
	out.default_font_size = CandlelitStyles.THEME.default_font_size
	return out


static func make_theme(scale: float = 1.0) -> Theme:
	var out := game_theme()
	out.default_font_size = roundi(TEXT_SIZE * scale)
	_set_sizes(out, scale)
	_add_panels(out)
	_add_buttons(out, scale)
	_add_fields(out, scale)
	_add_scroll_bars(out)
	return out


## How much larger than usual the words are
static func scale_of(control: Control) -> float:
	return control.get_theme_default_font_size() / float(TEXT_SIZE)


# Building blocks


static func box(parent: Node, separation: int = 8, is_row: bool = false) -> BoxContainer:
	var out: BoxContainer = HBoxContainer.new() if is_row else VBoxContainer.new()
	out.add_theme_constant_override("separation", separation)
	parent.add_child(out)
	return out


static func panel(parent: Node, variation: StringName) -> PanelContainer:
	var out := PanelContainer.new()
	out.theme_type_variation = variation
	parent.add_child(out)
	return out


static func label(parent: Node, text: String, variation: StringName = SMALL_INK_LABEL) -> Label:
	return CandlelitStyles.add_label(parent, text, variation)


## A label that stays on one line and ends in “…” if there's no room
static func short_label(parent: Node, text: String, variation: StringName) -> Label:
	var out := CandlelitStyles.add_label(parent, text, variation)
	out.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	out.custom_minimum_size.x = 20.0
	return out


static func button(
	parent: Node, text: String, action: Callable = Callable(), variation: StringName = QUIET_BUTTON
) -> Button:
	var out := Button.new()
	out.text = text
	out.theme_type_variation = variation
	out.focus_mode = Control.FOCUS_NONE
	if action.is_valid():
		out.pressed.connect(action)
	parent.add_child(out)
	return out


static func gap(parent: Node) -> Control:
	var out := Control.new()
	out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(out)
	return out


## Scrolls up and down, and gives its child the whole width
static func scroll(parent: Node) -> ScrollContainer:
	var out := ScrollContainer.new()
	# Unlike with DISABLED, something too wide is cut off instead of pushing the window wider
	out.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	out.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(out)
	return out


static func flat(
	fill: Color, radius: int = 8, pad: Vector2 = Vector2(12, 8), edge: Color = Color.TRANSPARENT
) -> StyleBoxFlat:
	var out := StyleBoxFlat.new()
	out.bg_color = fill
	out.set_corner_radius_all(radius)
	out.content_margin_left = pad.x
	out.content_margin_right = pad.x
	out.content_margin_top = pad.y
	out.content_margin_bottom = pad.y
	if edge.a > 0.0:
		out.set_border_width_all(1)
		out.border_color = edge
	return out


static func _set_sizes(out: Theme, scale: float) -> void:
	for type: StringName in [CandlelitStyles.INK_LABEL, &"Label", &"Button"]:
		out.set_font_size(&"font_size", type, roundi(TEXT_SIZE * scale))
	for type: StringName in [CandlelitStyles.INK_SOFT_LABEL, CandlelitStyles.SOFT_LABEL]:
		out.set_font_size(&"font_size", type, roundi(SMALL_SIZE * scale))
	for type: StringName in [CandlelitStyles.INK_HEADING_LABEL, CandlelitStyles.HEADING_LABEL]:
		out.set_font_size(&"font_size", type, roundi(HEADING_SIZE * scale))
	out.set_font_size(&"font_size", &"TooltipLabel", roundi(SMALL_SIZE * scale))
	out.set_type_variation(STEP_LABEL, &"Label")
	out.set_color(&"font_color", STEP_LABEL, CandlelitStyles.INK)
	out.set_font_size(&"font_size", STEP_LABEL, roundi(STEP_SIZE * scale))
	for kind: Array in [[SMALL_INK_LABEL, SOFT_INK], [WARNING_LABEL, ALARM], [NOTE_LABEL, ACCENT]]:
		out.set_type_variation(kind[0], &"Label")
		out.set_color(&"font_color", kind[0], kind[1])
		out.set_font_size(&"font_size", kind[0], roundi(SMALL_SIZE * scale))


static func _add_panels(out: Theme) -> void:
	var panels: Dictionary[StringName, StyleBoxFlat] = {
		PAGE_PANEL: flat(PAPER, 10, Vector2(22, 18)),
		CARD_PANEL: flat(PAPER_CARD, 8, Vector2(16, 14), Color(PAPER_EDGE, 0.7)),
		SIDE_PANEL: flat(SIDE, 0, Vector2(10, 10)),
	}
	for name in panels:
		out.set_type_variation(name, &"PanelContainer")
		out.set_stylebox(&"panel", name, panels[name])


static func _add_buttons(out: Theme, scale: float) -> void:
	var small := roundi(SMALL_SIZE * scale)
	_style_button(out, QUIET_BUTTON, ACCENT, Color(PAPER_EDGE, 0.0), Color(PAPER_EDGE, 0.45), small)
	_style_button(out, CHIP_BUTTON, CandlelitStyles.INK, Color(PAPER_EDGE, 0.5), PAPER_EDGE, small)
	_style_button(
		out, ROW_BUTTON, CandlelitStyles.CREAM, Color(SIDE_ROW, 0.0), SIDE_ROW, small, SELECTED
	)
	_style_button(
		out, TAB_BUTTON, CandlelitStyles.CREAM, Color(SIDE_ROW, 0.0), SIDE_ROW, small + 2, SELECTED
	)
	_style_button(out, DARK_CHIP_BUTTON, CandlelitStyles.CREAM, SIDE_ROW, SELECTED, small, SELECTED)
	for type: StringName in [
		&"Button",
		CandlelitStyles.GOLD_BUTTON,
		CandlelitStyles.INK_BUTTON,
		CandlelitStyles.LEAVE_BUTTON
	]:
		out.set_font_size(&"font_size", type, small + 1)
		for state: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"hover_pressed"]:
			if out.has_stylebox(state, type):
				var shape: StyleBox = out.get_stylebox(state, type).duplicate()
				shape.content_margin_top = 6
				shape.content_margin_bottom = 6
				shape.content_margin_left = 14
				shape.content_margin_right = 14
				out.set_stylebox(state, type, shape)


static func _style_button(
	out: Theme,
	name: StringName,
	ink: Color,
	fill: Color,
	hover: Color,
	size: int,
	pressed: Color = PAPER_EDGE
) -> void:
	out.set_type_variation(name, &"Button")
	out.set_font_size(&"font_size", name, size)
	for state: StringName in [
		&"font_color",
		&"font_hover_color",
		&"font_pressed_color",
		&"font_hover_pressed_color",
		&"font_focus_color"
	]:
		out.set_color(state, name, ink)
	out.set_color(&"font_disabled_color", name, Color(ink, 0.4))
	var pad := Vector2(10, 5)
	out.set_stylebox(&"normal", name, flat(fill, 7, pad))
	out.set_stylebox(&"disabled", name, flat(Color(fill, fill.a * 0.5), 7, pad))
	out.set_stylebox(&"hover", name, flat(hover, 7, pad))
	out.set_stylebox(&"pressed", name, flat(pressed, 7, pad))
	out.set_stylebox(&"hover_pressed", name, flat(pressed, 7, pad))
	out.set_stylebox(&"focus", name, StyleBoxEmpty.new())


static func _add_fields(out: Theme, scale: float) -> void:
	var quiet := flat(PAPER_FIELD, 6, Vector2(12, 8), Color(PAPER_EDGE, 0.55))
	var lit := flat(PAPER_FIELD, 6, Vector2(12, 8), ACCENT)
	lit.set_border_width_all(2)
	lit.draw_center = false
	for type: StringName in [&"TextEdit", &"LineEdit"]:
		out.set_stylebox(&"normal", type, quiet)
		out.set_stylebox(&"read_only", type, quiet)
		out.set_stylebox(&"focus", type, lit)
		out.set_font(&"font", type, out.default_font)
		out.set_font_size(&"font_size", type, roundi(TEXT_SIZE * scale))
		out.set_color(&"font_color", type, CandlelitStyles.INK)
		out.set_color(&"font_readonly_color", type, SOFT_INK)
		out.set_color(&"font_uneditable_color", type, SOFT_INK)
		out.set_color(&"font_placeholder_color", type, FAINT_INK)
		out.set_color(&"caret_color", type, ACCENT)
		out.set_color(&"selection_color", type, Color(CandlelitStyles.GOLD, 0.55))
		out.set_color(&"font_selected_color", type, CandlelitStyles.INK)
	out.set_constant(&"line_spacing", &"TextEdit", roundi(5 * scale))
	out.set_constant(&"caret_width", &"LineEdit", 2)
	out.set_constant(&"caret_width", &"TextEdit", 2)


static func _add_scroll_bars(out: Theme) -> void:
	for type: StringName in [&"VScrollBar", &"HScrollBar"]:
		out.set_stylebox(&"scroll", type, flat(Color(0, 0, 0, 0.0), 5, Vector2(5, 5)))
		out.set_stylebox(&"grabber", type, flat(Color(PAPER_EDGE, 0.55), 5, Vector2(5, 5)))
		out.set_stylebox(&"grabber_highlight", type, flat(PAPER_EDGE, 5, Vector2(5, 5)))
		out.set_stylebox(&"grabber_pressed", type, flat(CandlelitStyles.GOLD, 5, Vector2(5, 5)))
