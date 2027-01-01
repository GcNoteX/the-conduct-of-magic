class_name SidebarView
extends HudView

## The layout the town started with: a small box in the corner, and a wide drawer with everything
## that the map makes room for

const DRAWER_WIDTH := 660.0
const CORNER_WIDTH := 340.0
const MARGIN := 20

var sidebar: TownSidebar
## The time, gold and energy while the drawer is closed
var status: TownStatus
## How far the drawer is out, from 0 to 1
var out := 0.0:
	set(value):
		out = value
		_lay_out()

var _corner: PanelContainer


func _ready() -> void:
	_corner = PanelContainer.new()
	_corner.custom_minimum_size.x = CORNER_WIDTH
	_corner.mouse_force_pass_scroll_events = false
	_corner.set_anchors_and_offsets_preset(
		Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_MINSIZE, MARGIN
	)
	_corner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	add_child(_corner)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_corner.add_child(box)
	status = TownStatus.new()
	box.add_child(status)
	var button := CandlelitStyles.add_button(box, "Bag and quests", open.bind(Part.BAG))
	button.tooltip_text = "Tab"
	sidebar = TownSidebar.new()
	sidebar.ledger = ledger
	sidebar.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	sidebar.wants_to_close.connect(open.bind(Part.NONE))
	add_child(sidebar)
	_lay_out()


func show_session() -> void:
	sidebar.show_session(ledger.session)
	status.show_session(ledger.session)


func refresh() -> void:
	sidebar.refresh()
	status.refresh()


func pass_time(tick: float) -> void:
	sidebar.pass_time(tick)
	status.pass_time(tick)


func open(new_part: Part) -> void:
	super(new_part)
	_slide(^"out", new_part != Part.NONE)


func open_drawer() -> Control:
	return sidebar if part != Part.NONE else null


func map_margins() -> Vector4:
	return Vector4(0.0, 0.0, DRAWER_WIDTH * out, 0.0)


func corner_size() -> Vector2:
	return _corner.size + Vector2.ONE * MARGIN if part == Part.NONE else Vector2.ZERO


func _lay_out() -> void:
	if sidebar == null:
		return
	sidebar.offset_left = -DRAWER_WIDTH * out
	sidebar.offset_right = DRAWER_WIDTH * (1.0 - out)
	sidebar.visible = out > 0.0
	# The drawer slides over the corner, which shows the same things
	_corner.modulate.a = clampf(1.0 - out * 2.0, 0.0, 1.0)
	_corner.visible = out < 0.5
	moved.emit()
