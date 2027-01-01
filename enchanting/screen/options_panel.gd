class_name EnchantingOptionsPanel
extends PanelContainer

## What the player can change about the enchanting screen, and the keys it knows. Every change
## takes effect at once.

signal closed

const WIDTH := 620.0
const KEYS: Dictionary[String, String] = {
	"1 to 9": "Insert a reagent",
	"Shift and 1 to 9": "Take one out",
	"Ctrl+Z, Ctrl+Y": "Undo, redo",
	"Tab": "Pick the next enchantment",
	"H": "Show or hide where it fits",
	"R, F": "Turn it, flip it",
	"Wheel, + and −": "Closer, further",
	"Right mouse button": "Drag the binding when close",
	"Esc": "Stop, or put it away",
}

var _layout: OptionButton
var _hints: OptionButton
var _names: CheckButton
var _less_motion: CheckButton


func _ready() -> void:
	custom_minimum_size.x = WIDTH
	var box := VBoxContainer.new()
	add_child(box)
	CandlelitStyles.add_label(box, "Options", CandlelitStyles.HEADING_LABEL)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	box.add_child(grid)
	_layout = _add_choice(grid, "Layout", EnchantingLayout.NAMES, EnchantingOptions.set_layout)
	_hints = _add_choice(
		grid,
		"Show where it fits",
		EnchantingOptions.HINT_NAMES,
		func(index: int) -> void: EnchantingOptions.set_hints(index as EnchantingOptions.Hints)
	)
	_names = _add_switch(grid, "Name the nodes", EnchantingOptions.set_names_nodes)
	_less_motion = _add_switch(grid, "Less motion", EnchantingOptions.set_less_motion)
	CandlelitStyles.add_label(box, "Keys", CandlelitStyles.HEADING_LABEL)
	var keys := GridContainer.new()
	keys.columns = 2
	keys.add_theme_constant_override("h_separation", 24)
	keys.add_theme_constant_override("v_separation", 4)
	box.add_child(keys)
	for key in KEYS:
		CandlelitStyles.add_label(keys, key)
		CandlelitStyles.add_label(keys, KEYS[key], CandlelitStyles.SOFT_LABEL)
	CandlelitStyles.add_button(box, "Close", closed.emit)
	Settings.changed.connect(_refresh)
	_refresh()


func _refresh() -> void:
	_layout.select(EnchantingOptions.layout())
	_hints.select(EnchantingOptions.hints())
	_names.set_pressed_no_signal(EnchantingOptions.names_nodes())
	_less_motion.set_pressed_no_signal(EnchantingOptions.less_motion())


func _add_choice(
	parent: Node, text: String, names: Array[String], action: Callable
) -> OptionButton:
	CandlelitStyles.add_label(parent, text)
	var out := OptionButton.new()
	out.focus_mode = Control.FOCUS_NONE
	for entry in names:
		out.add_item(entry)
	out.item_selected.connect(action)
	parent.add_child(out)
	return out


func _add_switch(parent: Node, text: String, action: Callable) -> CheckButton:
	CandlelitStyles.add_label(parent, text)
	var out := CheckButton.new()
	out.focus_mode = Control.FOCUS_NONE
	out.toggled.connect(action)
	parent.add_child(out)
	return out
