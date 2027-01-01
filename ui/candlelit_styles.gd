@tool
class_name CandlelitStyles
extends RefCounted

## Names of the type variations in the candlelit theme (res://ui/candlelit_theme.tres), used by
## the enchanting screen and the town map, and the colours code needs to draw with

const THEME := preload("res://ui/candlelit_theme.tres")

## Large serif title, gold
const TITLE_LABEL := &"TitleLabel"
## Section heading, gold
const HEADING_LABEL := &"HeadingLabel"
## Smaller, softer text
const SOFT_LABEL := &"SoftLabel"
## Dark text for parchment
const INK_LABEL := &"InkLabel"
const INK_SOFT_LABEL := &"InkSoftLabel"
const INK_HEADING_LABEL := &"InkHeadingLabel"
## A parchment sheet
const PARCHMENT_PANEL := &"ParchmentPanel"
## A lighter slip of paper lying on parchment
const SLIP_PANEL := &"SlipPanel"
## The one thing to press on a screen
const GOLD_BUTTON := &"GoldButton"
## A way out, such as going back to the map
const LEAVE_BUTTON := &"LeaveButton"
## A dark button on parchment
const INK_BUTTON := &"InkButton"
## A small switch or sorting button
const SMALL_BUTTON := &"SmallButton"
## A button that looks like a slip of paper, for parchment
const SLIP_BUTTON := &"SlipButton"

const NIGHT := Color("0b0711")
const DUSK := Color("1d1230")
const CREAM := Color("f6ebd6")
const GOLD := Color("f2c063")
const BRIGHT_GOLD := Color("ffd27a")
const WARNING := Color("ff7a5c")
const INK := Color("33200f")
const PARCHMENT := Color("f4e3bc")
## Something is ready to hand over
const READY := Color("8fd069")


static func add_label(parent: Node, text: String, variation: StringName = &"") -> Label:
	var out := Label.new()
	out.text = text
	out.theme_type_variation = variation
	parent.add_child(out)
	return out


## A label that wraps onto more lines instead of pushing its parent wider
static func add_text(parent: Node, text: String, variation: StringName = &"") -> Label:
	var out := add_label(parent, text, variation)
	out.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return out


static func add_button(
	parent: Node, text: String, action: Callable, variation: StringName = &""
) -> Button:
	var out := Button.new()
	out.text = text
	out.theme_type_variation = variation
	out.focus_mode = Control.FOCUS_NONE
	out.pressed.connect(action)
	parent.add_child(out)
	return out


static func add_picture(parent: Node, texture: Texture2D, size: Vector2) -> TextureRect:
	var out := TextureRect.new()
	out.texture = texture
	out.custom_minimum_size = size
	out.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	out.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	out.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	parent.add_child(out)
	return out


static func clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


## A number with commas, such as 1,000
static func number(value: int) -> String:
	var out := str(absi(value))
	for i in range(out.length() - 3, 0, -3):
		out = out.insert(i, ",")
	return ("-" if value < 0 else "") + out


## What somebody says, in quote marks. Quote marks inside it become single ones.
static func spoken(words: String) -> String:
	return "“%s”" % words.replace("“", "‘").replace("”", "’")


## How wide a text is in a label or button, to leave room for the longest thing it can say
static func text_width(control: Control, text: String) -> float:
	var font := control.get_theme_font("font")
	var font_size := control.get_theme_font_size("font_size")
	return ceilf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)


## How tall a text is in a label of some width, with as many lines as it needs
static func text_height(label: Label, text: String, width: float) -> float:
	var font := label.get_theme_font("font")
	var font_size := label.get_theme_font_size("font_size")
	var line := font.get_height(font_size)
	var lines := ceilf(
		(font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, font_size).y) / line
	)
	return ceilf(lines * (line + label.get_theme_constant("line_spacing")))
