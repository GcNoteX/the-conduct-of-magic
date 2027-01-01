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

const NIGHT := Color("0b0711")
const DUSK := Color("1d1230")
const CREAM := Color("f6ebd6")
const GOLD := Color("f2c063")
const BRIGHT_GOLD := Color("ffd27a")
const WARNING := Color("ff7a5c")
const INK := Color("33200f")
