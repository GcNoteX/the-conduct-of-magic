@tool
class_name StoryOverviewPage
extends StoryPage

## The whole world's cause and effect as one picture. Drag to move, wheel to zoom, and click
## anything to open it.

const LEAST_ZOOM := 0.3
const MOST_ZOOM := 2.0
const READABLE_ZOOM := 0.8
## The largest it gets by itself
const WIDEST_ZOOM := 1.25
const ZOOM_STEP := 1.12
const MARGIN := 40.0
const DRAG_START := 5.0
const FILLS: Dictionary[StoryGraph.Kind, Color] = {
	StoryGraph.Kind.QUEST: StoryLook.PAPER_CARD,
	StoryGraph.Kind.MARK: CandlelitStyles.GOLD,
	StoryGraph.Kind.LESSON: Color("bfa5e8"),
	StoryGraph.Kind.EFFECT: StoryLook.PAPER,
	StoryGraph.Kind.VISITORS: StoryLook.PAPER,
}

var _board: Control
var _graph: StoryGraph
var _zoom := 1.0
var _corner := Vector2.ZERO
var _lit: Array[StoryGraph.Box] = []
var _hovered: StoryGraph.Box
var _pressed_at := Vector2.INF
var _is_dragging := false


func sync() -> void:
	_graph = StoryGraph.new(desk.world())
	_hover(null)
	_board.queue_redraw()


func sync_problems() -> void:
	_board.queue_redraw()


## Shows all of it at once, or from the top if `is_readable` and it would get too small
func show_all(is_readable: bool = false) -> void:
	var area := _graph.bounds().grow(MARGIN)
	var fit := minf(_board.size.x / area.size.x, _board.size.y / area.size.y)
	_zoom = clampf(fit, READABLE_ZOOM if is_readable else LEAST_ZOOM, WIDEST_ZOOM)
	_corner = area.get_center() - _board.size / 2.0 / _zoom
	if _board.size.y / _zoom < area.size.y:
		_corner.y = area.position.y
	_board.queue_redraw()


func _build() -> void:
	var box := StoryLook.box(self, 0)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top := StoryLook.box(StoryLook.panel(box, StoryLook.SIDE_PANEL), 8, true)
	StoryLook.short_label(
		top,
		"Quests on the left, what they leave done for good, and everything that waits for it.",
		CandlelitStyles.SOFT_LABEL
	)
	StoryLook.button(top, "Show all", show_all.bind(false), StoryLook.ROW_BUTTON)
	_board = Control.new()
	_board.clip_contents = true
	_board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_board.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	box.add_child(_board)
	_board.draw.connect(_draw_board)
	_board.gui_input.connect(_on_board_input)


func _on_board_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		if _pressed_at.is_finite():
			_is_dragging = _is_dragging or event.position.distance_to(_pressed_at) > DRAG_START
			if _is_dragging:
				_corner -= event.relative / _zoom
				_board.queue_redraw()
		else:
			_hover(_box_at(event.position))
	elif event is InputEventMouseButton:
		_on_button(event)


func _on_button(event: InputEventMouseButton) -> void:
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN] and event.pressed:
		var point := event.position / _zoom + _corner
		var is_in := event.button_index == MOUSE_BUTTON_WHEEL_UP
		_zoom = clampf(_zoom * (ZOOM_STEP if is_in else 1.0 / ZOOM_STEP), LEAST_ZOOM, MOST_ZOOM)
		_corner = point - event.position / _zoom
		_board.queue_redraw()
	elif event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT]:
		if event.pressed:
			_pressed_at = event.position
			_is_dragging = false
			return
		_pressed_at = Vector2.INF
		var box := _box_at(event.position)
		if not _is_dragging and box != null and box.target != null:
			desk.go_to(box.target)


func _box_at(at: Vector2) -> StoryGraph.Box:
	for box in _graph.boxes:
		if box.area.has_point(at / _zoom + _corner):
			return box
	return null


func _hover(box: StoryGraph.Box) -> void:
	if box == _hovered and _hovered != null:
		return
	_hovered = box
	_lit.clear()
	if box != null:
		_lit = _graph.joined_to(box)
	var is_link := box != null and box.target != null
	_board.mouse_default_cursor_shape = CURSOR_POINTING_HAND if is_link else CURSOR_ARROW
	_board.queue_redraw()


func _draw_board() -> void:
	if _graph == null:
		return
	_board.draw_set_transform(-_corner * _zoom, 0.0, Vector2.ONE * _zoom)
	for line in _graph.lines:
		_draw_line(line[0], line[1])
	for box in _graph.boxes:
		_draw_box(box)
	_board.draw_set_transform(Vector2.ZERO)


func _draw_line(from: StoryGraph.Box, to: StoryGraph.Box) -> void:
	var start := Vector2(from.area.end.x, from.area.get_center().y)
	var end := Vector2(to.area.position.x, to.area.get_center().y)
	var reach := maxf(absf(end.x - start.x) * 0.5, 40.0)
	var curve := Curve2D.new()
	curve.add_point(start, Vector2.ZERO, Vector2(reach, 0))
	curve.add_point(end, Vector2(-reach, 0), Vector2.ZERO)
	var is_lit := from in _lit and to in _lit
	var colour := CandlelitStyles.BRIGHT_GOLD if is_lit else Color(CandlelitStyles.CREAM, 0.35)
	if not is_lit and not _lit.is_empty():
		colour.a = 0.15
	_board.draw_polyline(curve.tessellate(4), colour, 3.0 if is_lit else 2.0, true)
	_board.draw_circle(end, 4.0, colour, true, -1.0, true)


func _draw_box(box: StoryGraph.Box) -> void:
	var fade := 1.0 if _lit.is_empty() or box in _lit else 0.35
	var fill := CandlelitStyles.WARNING if box.is_wrong else FILLS[box.kind]
	var style := StoryLook.flat(Color(fill, fade), 22 if box.kind == StoryGraph.Kind.MARK else 9)
	if box == _hovered:
		style.set_border_width_all(3)
		style.border_color = CandlelitStyles.BRIGHT_GOLD
	_board.draw_style_box(style, box.area)
	var left := box.area.position.x + 14.0
	if box.picture != null:
		var side := box.area.size.y - 12.0
		var spot := Rect2(box.area.position + Vector2.ONE * 6.0, Vector2.ONE * side)
		_board.draw_texture_rect(box.picture, spot, false, Color(Color.WHITE, fade))
		left = spot.end.x + 10.0
	var width := box.area.end.x - left - 10.0
	var middle := box.area.get_center().y
	var ink := Color(CandlelitStyles.INK, fade)
	if box.note.is_empty():
		_write(box.text, Vector2(left, middle + 6.0), width, StoryLook.TEXT_SIZE - 1, ink)
	else:
		_write(box.text, Vector2(left, middle - 2.0), width, StoryLook.TEXT_SIZE, ink)
		_write(box.note, Vector2(left, middle + 17.0), width, StoryLook.SMALL_SIZE - 1, ink)
	_draw_dot(box)


func _write(text: String, at: Vector2, width: float, size: int, colour: Color) -> void:
	var line := TextLine.new()
	line.add_string(text, CandlelitStyles.THEME.default_font, size)
	line.width = width
	line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.draw(_board.get_canvas_item(), at - Vector2(0, line.get_line_ascent()), colour)


func _draw_dot(box: StoryGraph.Box) -> void:
	if box.kind != StoryGraph.Kind.QUEST:
		return
	if desk.problems_in(box.target).any(func(p: StoryProblem) -> bool: return p.is_serious()):
		_board.draw_circle(
			Vector2(box.area.end.x - 8.0, box.area.position.y + 8.0),
			7.0,
			CandlelitStyles.WARNING,
			true,
			-1.0,
			true
		)
