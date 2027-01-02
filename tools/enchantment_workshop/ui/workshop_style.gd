@tool
class_name WorkshopStyle
extends RefCounted

## The workshop's look: the game's candlelit theme, a little smaller, with the boxes to type in
## that the game itself doesn't need. Sizes go through `px`, so the whole workshop can be made
## smaller to fit inside the editor.

const BACKDROP := Color("120b1c")
const CARD := Color("1a1028")
const EDGE := Color("3b2857")
const GOOD := Color("8fd069")
const BAD := Color("ff7a5c")
const QUIET := Color("cdbfd6")
## A button that is switched on
const PICK_BUTTON := &"PickButton"
## A button without a box until the mouse is on it
const QUIET_BUTTON := &"QuietButton"
const CARD_PANEL := &"CardPanel"
const SMALL_LABEL := &"SmallLabel"

## On a whole screen of its own
const FULL_SCALE := 0.94

const TEXT_SIZE := 21
const SMALL_TEXT_SIZE := 18
const HEADING_SIZE := 27
const TITLE_SIZE := 36

## How large everything is. At 1 it is as large as the game's own screens.
static var scale := FULL_SCALE


static func px(value: float) -> float:
	return roundf(value * scale)


static func size(width: float, height: float) -> Vector2:
	return Vector2(px(width), px(height))


static func make_theme() -> Theme:
	var out: Theme = CandlelitStyles.THEME.duplicate(true)
	out.default_font_size = int(px(TEXT_SIZE))
	for type in out.get_type_list():
		for name in out.get_constant_list(type):
			out.set_constant(name, type, int(px(out.get_constant(name, type))))
		for name in out.get_font_size_list(type):
			out.set_font_size(name, type, int(px(out.get_font_size(name, type))))
		for name in out.get_stylebox_list(type):
			var box := out.get_stylebox(name, type).duplicate() as StyleBox
			if box is StyleBoxFlat:
				_shrink(box)
			out.set_stylebox(name, type, box)
	out.set_font_size(&"font_size", CandlelitStyles.HEADING_LABEL, int(px(HEADING_SIZE)))
	out.set_font_size(&"font_size", CandlelitStyles.TITLE_LABEL, int(px(TITLE_SIZE)))
	out.set_font_size(&"font_size", CandlelitStyles.SOFT_LABEL, int(px(SMALL_TEXT_SIZE)))
	out.set_font_size(&"font_size", &"Button", int(px(TEXT_SIZE - 2)))
	_add_buttons(out)
	_add_panels(out)
	_add_fields(out)
	_add_bars(out)
	_shut_out_editor(out)
	return out


## What the game's theme leaves open would otherwise come from the editor's own theme, which pads
## its labels and tints its pictures
static func _shut_out_editor(out: Theme) -> void:
	out.set_stylebox(&"normal", &"Label", StyleBoxEmpty.new())
	out.set_stylebox(&"panel", &"ScrollContainer", StyleBoxEmpty.new())
	out.set_stylebox(&"focus", &"ScrollContainer", StyleBoxEmpty.new())
	out.set_color(&"font_shadow_color", &"Label", Color(0, 0, 0, 0))
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"focus"]:
		out.set_color("icon_%s_color" % state, &"Button", Color.WHITE)
	out.set_color(&"icon_disabled_color", &"Button", Color(1, 1, 1, 0.4))


static func _shrink(box: StyleBoxFlat) -> void:
	for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		var margin := box.get_content_margin(side)
		var tight := 0.62 if side in [SIDE_TOP, SIDE_BOTTOM] else 0.75
		box.set_content_margin(side, maxf(0.0, roundf(margin * scale * tight)))
	box.set_corner_radius_all(int(px(box.corner_radius_top_left)))


static func _flat(colour: Color, edge: Color, pad: Vector2, radius: float = 10) -> StyleBoxFlat:
	var out := StyleBoxFlat.new()
	out.bg_color = colour
	out.border_color = edge
	out.set_border_width_all(0 if edge.a == 0.0 else maxi(1, int(px(2))))
	out.set_corner_radius_all(int(px(radius)))
	out.content_margin_left = px(pad.x)
	out.content_margin_right = px(pad.x)
	out.content_margin_top = px(pad.y)
	out.content_margin_bottom = px(pad.y)
	return out


static func _add_buttons(out: Theme) -> void:
	var clear := Color(0, 0, 0, 0)
	var pad := Vector2(14, 7)
	out.set_type_variation(PICK_BUTTON, &"Button")
	out.set_stylebox(&"normal", PICK_BUTTON, _flat(Color("20143a"), EDGE, pad))
	out.set_stylebox(&"hover", PICK_BUTTON, _flat(Color("2f1f50"), EDGE, pad))
	for state: StringName in [&"pressed", &"hover_pressed"]:
		out.set_stylebox(state, PICK_BUTTON, _flat(Color("4a3016"), CandlelitStyles.GOLD, pad))
		out.set_color("font_%s_color" % state, PICK_BUTTON, CandlelitStyles.BRIGHT_GOLD)
	out.set_type_variation(QUIET_BUTTON, &"Button")
	out.set_stylebox(&"normal", QUIET_BUTTON, _flat(clear, clear, pad))
	out.set_stylebox(&"hover", QUIET_BUTTON, _flat(Color("2f1f50"), clear, pad))
	out.set_stylebox(&"pressed", QUIET_BUTTON, _flat(Color("3b2857"), clear, pad))
	out.set_stylebox(&"disabled", QUIET_BUTTON, _flat(clear, clear, pad))


static func _add_panels(out: Theme) -> void:
	out.set_type_variation(CARD_PANEL, &"PanelContainer")
	out.set_stylebox(&"panel", CARD_PANEL, _flat(CARD, EDGE, Vector2(18, 14), 14))
	out.set_type_variation(SMALL_LABEL, &"Label")
	out.set_font_size(&"font_size", SMALL_LABEL, int(px(SMALL_TEXT_SIZE)))
	var menu := _flat(Color("20143a"), EDGE, Vector2(12, 10))
	out.set_stylebox(&"panel", &"PopupMenu", menu)
	out.set_stylebox(&"panel", &"PopupPanel", menu)
	out.set_stylebox(
		&"hover", &"PopupMenu", _flat(Color("3b2857"), Color(0, 0, 0, 0), Vector2(6, 4))
	)
	out.set_color(&"font_color", &"PopupMenu", CandlelitStyles.CREAM)
	out.set_color(&"font_hover_color", &"PopupMenu", CandlelitStyles.BRIGHT_GOLD)
	out.set_constant(&"v_separation", &"PopupMenu", int(px(10)))


static func _add_fields(out: Theme) -> void:
	var pad := Vector2(12, 7)
	for type: StringName in [&"LineEdit", &"TextEdit"]:
		out.set_stylebox(&"normal", type, _flat(Color("0e0818"), EDGE, pad))
		out.set_stylebox(&"read_only", type, _flat(Color("0e0818"), Color(EDGE, 0.5), pad))
		out.set_stylebox(&"focus", type, _flat(Color(0, 0, 0, 0), CandlelitStyles.GOLD, pad))
		out.set_color(&"font_color", type, CandlelitStyles.CREAM)
		out.set_color(&"font_placeholder_color", type, Color(QUIET, 0.55))
		out.set_color(&"caret_color", type, CandlelitStyles.BRIGHT_GOLD)
		out.set_color(&"selection_color", type, Color(CandlelitStyles.GOLD, 0.35))


static func _add_bars(out: Theme) -> void:
	for type: StringName in [&"VScrollBar", &"HScrollBar"]:
		var track := _flat(Color(0, 0, 0, 0), Color(0, 0, 0, 0), Vector2(4, 4), 5)
		out.set_stylebox(&"scroll", type, track)
		for state: StringName in [&"grabber", &"grabber_highlight", &"grabber_pressed"]:
			var colour := EDGE if state == &"grabber" else Color("6a4d96")
			out.set_stylebox(state, type, _flat(colour, Color(0, 0, 0, 0), Vector2(4, 4), 5))


# --- Small pieces used by every page ---


static func add_column(parent: Node, gap: float = 10) -> VBoxContainer:
	var out := VBoxContainer.new()
	out.add_theme_constant_override("separation", int(px(gap)))
	parent.add_child(out)
	return out


static func add_row(parent: Node, gap: float = 10) -> HBoxContainer:
	var out := HBoxContainer.new()
	out.add_theme_constant_override("separation", int(px(gap)))
	parent.add_child(out)
	return out


## A row that goes on to the next line when it is full
static func add_flow(parent: Node, gap: float = 8) -> HFlowContainer:
	var out := HFlowContainer.new()
	out.add_theme_constant_override("h_separation", int(px(gap)))
	out.add_theme_constant_override("v_separation", int(px(gap)))
	parent.add_child(out)
	return out


## A framed box with a heading. Returns the column inside it.
static func add_card(parent: Node, heading: String = "", grows: bool = false) -> VBoxContainer:
	var card := PanelContainer.new()
	card.theme_type_variation = CARD_PANEL
	if grows:
		card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(card)
	var out := add_column(card, 8)
	if not heading.is_empty():
		CandlelitStyles.add_label(out, heading, CandlelitStyles.HEADING_LABEL)
	return out


## A column that scrolls when it is too long
static func add_scroll(parent: Node, gap: float = 10) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	var inset := MarginContainer.new()
	inset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inset.add_theme_constant_override("margin_right", int(px(10)))
	scroll.add_child(inset)
	return add_column(inset, gap)


static func add_small(parent: Node, text: String, colour: Color = QUIET) -> Label:
	var out := CandlelitStyles.add_text(parent, text, SMALL_LABEL)
	out.add_theme_color_override("font_color", colour)
	return out


## Tells more about some words while the mouse is on them
static func explain(words: Control, text: String) -> void:
	words.mouse_filter = Control.MOUSE_FILTER_STOP
	words.mouse_default_cursor_shape = Control.CURSOR_HELP
	words.tooltip_text = text


static func add_space(parent: Node) -> Control:
	var out := Control.new()
	out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(out)
	return out


## Buttons of which one is on. `picked` gets the number of the one that was pressed.
static func add_choices(parent: Node, names: Array, now: int, picked: Callable) -> Array[Button]:
	var out: Array[Button] = []
	var group := ButtonGroup.new()
	for i in names.size():
		var button := CandlelitStyles.add_button(parent, names[i], picked.bind(i), PICK_BUTTON)
		button.toggle_mode = true
		button.button_group = group
		button.set_pressed_no_signal(i == now)
		out.append(button)
	return out


## Fills a button with a picture and some text beside it. Returns the column the text is in.
static func fill_button(
	button: Button, picture: Control, text: String, colour: Color = CandlelitStyles.CREAM
) -> VBoxContainer:
	var row := add_row(button)
	row.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, int(px(7))
	)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(picture)
	var out := add_column(row, 0)
	out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	out.alignment = BoxContainer.ALIGNMENT_CENTER
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := CandlelitStyles.add_text(out, text)
	label.add_theme_color_override("font_color", colour)
	return out


## The picture of a draft: the finished enchantment, the reagent, or something made of the essence
static func picture_of(item: WorkshopItem, picture: float) -> Control:
	if item.kind == WorkshopItem.Kind.ENCHANTMENT:
		var preview := ShapePreview.new(item.draft)
		preview.custom_minimum_size = size(picture, picture)
		return preview
	var out := TextureRect.new()
	out.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	out.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	out.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	out.custom_minimum_size = size(picture, picture)
	if item.kind == WorkshopItem.Kind.REAGENT:
		out.texture = item.draft.icon
	else:
		var things := TownUses.goods_of(item.draft.id)
		out.texture = null if things.is_empty() else things[0].icon
	return out


## A button that stays down while it is on
static func add_switch(parent: Node, text: String, toggled: Callable) -> Button:
	var out := Button.new()
	out.text = text
	out.theme_type_variation = PICK_BUTTON
	out.focus_mode = Control.FOCUS_NONE
	out.toggle_mode = true
	out.toggled.connect(toggled)
	parent.add_child(out)
	return out


## The pictures of a row of reagents, in order
static func add_reagents(
	parent: Node, reagents: Array[ReagentDefinition], picture: float = 30
) -> HBoxContainer:
	var out := add_row(parent, 2)
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for reagent in reagents:
		if reagent.icon != null:
			CandlelitStyles.add_picture(out, reagent.icon, size(picture, picture))
		else:
			add_small(out, reagent.display_name.left(2), reagent.colour)
	return out


## The dark sheet bindings are drawn on, as on the enchanting screen
static func night_box() -> StyleBoxFlat:
	return _flat(CandlelitStyles.NIGHT, EDGE, Vector2.ZERO, 18)


## One coloured cell of a table
static func cell_box(colour: Color) -> StyleBoxFlat:
	return _flat(colour, Color(0, 0, 0, 0), Vector2(8, 6), 8)
