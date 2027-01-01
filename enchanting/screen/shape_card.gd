class_name ShapeCard
extends PanelContainer

## One enchantment to draw: its picture, the nodes it needs and how far along it is. Clicking it
## picks it, which shows where it fits.

signal picked(shape: EnchantmentShape)
signal turn_wanted(shape: EnchantmentShape)
signal flip_wanted(shape: EnchantmentShape)

enum Form { TILE, ROW, PAGE, TAB }

const PICTURE_SIZES: Dictionary[Form, Vector2] = {
	Form.TILE: Vector2(120, 84),
	Form.ROW: Vector2(104, 100),
	Form.PAGE: Vector2(320, 236),
	Form.TAB: Vector2(120, 56),
}
## How dark the picture is when it can't be made with what the player has
const IMPOSSIBLE := Color(0.5, 0.5, 0.55)

var shape: EnchantmentShape

var _form: Form
var _preview: ShapePreview
var _title: Label
var _status: Label
var _is_picked := false
var _is_hovered := false


func _init(new_shape: EnchantmentShape, form: Form) -> void:
	shape = new_shape
	_form = form
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL if form == Form.TILE else Control.SIZE_FILL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(_set_hovered.bind(true))
	mouse_exited.connect(_set_hovered.bind(false))
	_build()
	_restyle()


func show_state(state: ShapeState, is_picked: bool) -> void:
	_status.text = state.short_text()
	tooltip_text = state.problem
	_preview.modulate = IMPOSSIBLE if state.is_impossible else Color.WHITE
	var colour := CandlelitStyles.CREAM
	if state.is_on_board:
		colour = CandlelitStyles.READY
	elif not state.problem.is_empty() and (state.has_board or state.is_impossible):
		colour = CandlelitStyles.WARNING.lightened(0.25)
	elif state.drawn > 0:
		colour = CandlelitStyles.BRIGHT_GOLD
	_status.add_theme_color_override(&"font_color", colour)
	if _is_picked != is_picked:
		_is_picked = is_picked
		_restyle()


func set_turn(turn: int) -> void:
	if _preview.turn != turn:
		_preview.turn = turn


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			picked.emit(shape)
		accept_event()


func _build() -> void:
	var is_row := _form == Form.ROW or _form == Form.PAGE
	var box: BoxContainer = HBoxContainer.new() if is_row else VBoxContainer.new()
	box.add_theme_constant_override("separation", 10 if is_row else 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	_preview = ShapePreview.new(shape)
	_preview.custom_minimum_size = PICTURE_SIZES[_form]
	_preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_preview)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 2)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(words)
	var heading := CandlelitStyles.HEADING_LABEL if _form == Form.PAGE else &""
	_title = CandlelitStyles.add_label(words, shape.display_name, heading)
	if _form == Form.PAGE:
		CandlelitStyles.add_label(words, shape.summary)
	if _form != Form.TAB:
		words.add_child(NodeTally.new(shape))
	_status = CandlelitStyles.add_label(words, "")
	for label: Node in words.get_children():
		if label is Label:
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if _form == Form.TAB:
		return
	var turns := HBoxContainer.new()
	turns.alignment = BoxContainer.ALIGNMENT_CENTER
	turns.add_theme_constant_override("separation", 6)
	(words if is_row else box).add_child(turns)
	var turn := CandlelitStyles.add_button(turns, "Turn", func() -> void: turn_wanted.emit(shape))
	var flip := CandlelitStyles.add_button(turns, "Flip", func() -> void: flip_wanted.emit(shape))
	for button: Button in [turn, flip]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.custom_minimum_size.y = 40


func _set_hovered(hovered: bool) -> void:
	# Going from the card onto its own buttons isn't leaving it
	_is_hovered = hovered or Rect2(Vector2.ZERO, size).has_point(get_local_mouse_position())
	_restyle()


func _restyle() -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = CandlelitStyles.DUSK.lightened(0.05 if _is_hovered else 0.0)
	box.border_color = Color("5a4580")
	if _is_hovered:
		box.border_color = Color("8f78c0")
	if _is_picked:
		box.border_color = CandlelitStyles.BRIGHT_GOLD
	box.set_border_width_all(3 if _is_picked else 2)
	box.set_corner_radius_all(12)
	box.set_content_margin_all(10.0)
	add_theme_stylebox_override("panel", box)
