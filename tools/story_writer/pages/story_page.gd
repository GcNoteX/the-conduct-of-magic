@tool
class_name StoryPage
extends HBoxContainer

## One tab of the story tool. After any change it only brings its fields up to date, and builds
## itself again when something was added, moved or taken away, so the writer never loses their
## place.

const LIST_WIDTH := 290.0
const PAGE_EDGE := 18.0
const ROW_HEIGHT := 56.0
## Longer lines than this are hard to read, so the page gets no wider
const WIDEST_PAGE := 1180.0
## From here on there is room for two columns
const WIDE_PAGE := 860.0
## How long a page that was just built can take to have its final sizes
const FRAMES_TO_SETTLE := 10
## Room kept above and below a field that's brought into view
const VIEW_EDGE := 48.0

var desk: StoryDesk
## The quest, visitor or person that is open, or null
var shown: Resource

var _signature: Array = []
var _is_resizing := false
var _list: VBoxContainer
var _scroll: ScrollContainer
## What the page is built in, inside `_scroll`
var _sheet: VBoxContainer


func set_up(new_desk: StoryDesk) -> void:
	desk = new_desk
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 0)
	_build()
	get_viewport().gui_focus_changed.connect(_on_focus_changed)


## Opens something, with one of its fields in view if that's asked for
func open(thing: Resource, inner: Resource = null, property: StringName = &"") -> void:
	if thing != shown:
		shown = thing
		sync()
		if _scroll != null:
			_scroll.scroll_vertical = 0
	if property != &"":
		_find_field.call_deferred(inner if inner != null else thing, property)


## Shows the story as it is now
func sync() -> void:
	var now := _sign()
	if now != _signature:
		_signature = now
		var at := _scroll.scroll_vertical if _scroll != null else 0
		_rebuild()
		if _scroll != null:
			_put_scroll_back.call_deferred(at)
		_refresh_list()
	else:
		# The list follows once the story has been read through, not with every letter
		for view in fields():
			view.refresh()


## Shows problems next to their fields
func sync_problems() -> void:
	for view in fields():
		view.show_problems()
	_refresh_list()


func fields() -> Array[StoryFieldView]:
	var out: Array[StoryFieldView] = []
	for node in get_tree().get_nodes_in_group(StoryGroups.FIELDS):
		if is_ancestor_of(node) and not node.is_queued_for_deletion():
			out.append(node)
	return out


## Everything that decides how the page is built. Different things mean it's built again.
func _sign() -> Array:
	return [shown]


func _build() -> void:
	pass


func _rebuild() -> void:
	pass


func _refresh_list() -> void:
	pass


## The dark column on the left, with a button for something new on top
func _build_list(new_text: String, action: Callable) -> VBoxContainer:
	var side := StoryLook.panel(self, StoryLook.SIDE_PANEL)
	side.custom_minimum_size.x = LIST_WIDTH
	var box := StoryLook.box(side, 8)
	var button := StoryLook.button(box, new_text, action, CandlelitStyles.GOLD_BUTTON)
	button.custom_minimum_size.y = 38.0
	var scroll := StoryLook.scroll(box)
	_list = StoryLook.box(scroll, 2) as VBoxContainer
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return box as VBoxContainer


## The page on the right, which scrolls
func _build_sheet() -> void:
	_scroll = StoryLook.scroll(self)
	var edge := MarginContainer.new()
	edge.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side: StringName in [&"margin_top", &"margin_bottom"]:
		edge.add_theme_constant_override(side, int(PAGE_EDGE))
	_scroll.add_child(edge)
	_scroll.resized.connect(_on_resized.bind(edge))
	var paper := StoryLook.panel(edge, StoryLook.PAGE_PANEL)
	paper.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_sheet = StoryLook.box(paper, 14) as VBoxContainer


## Keeps the page in the middle, and no wider than is pleasant to read
func _on_resized(edge: MarginContainer) -> void:
	var scale := StoryLook.scale_of(self)
	var side := maxf((_scroll.size.x - WIDEST_PAGE * scale) / 2.0, PAGE_EDGE)
	edge.add_theme_constant_override(&"margin_left", roundi(side))
	edge.add_theme_constant_override(&"margin_right", roundi(side))
	if not _is_resizing:
		_is_resizing = true
		get_tree().process_frame.connect(_settle, CONNECT_ONE_SHOT)


## Builds the page again if a change of size calls for more or fewer columns
func _settle() -> void:
	_is_resizing = false
	if is_visible_in_tree() and _sign() != _signature:
		sync()


func _is_wide() -> bool:
	return _scroll.size.x > WIDE_PAGE * StoryLook.scale_of(self)


func _add_row(
	thing: Resource, picture: Resource, title: String, note: String, action: Callable
) -> Button:
	var row := StoryLook.button(_list, "", action, StoryLook.ROW_BUTTON)
	row.custom_minimum_size.y = ROW_HEIGHT * StoryLook.scale_of(self)
	row.toggle_mode = true
	row.set_pressed_no_signal(thing == shown)
	var box := StoryLook.box(row, 8, true)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, 0, 6)
	var face := Control.new()
	face.custom_minimum_size = Vector2(38, 38)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(face)
	StoryPicker.show_picture(face, picture)
	var words := StoryLook.box(box, -3)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	StoryLook.short_label(words, title, &"Label")
	if not note.is_empty():
		StoryLook.short_label(words, note, CandlelitStyles.SOFT_LABEL)
	_add_dot(box, thing)
	return row


## A dot for something with problems: red if it would trouble a player
func _add_dot(box: Node, thing: Resource) -> void:
	var problems := desk.problems_in(thing).filter(
		func(p: StoryProblem) -> bool: return p.kind != StoryProblem.Kind.NOTE
	)
	if problems.is_empty():
		return
	var is_serious := problems.any(func(p: StoryProblem) -> bool: return p.is_serious())
	var dot := Control.new()
	dot.custom_minimum_size = Vector2(14, 14)
	dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	dot.tooltip_text = "\n".join(problems.map(func(p: StoryProblem) -> String: return p.text))
	var colour := CandlelitStyles.WARNING if is_serious else Color(CandlelitStyles.GOLD, 0.7)
	dot.draw.connect(func() -> void: dot.draw_circle(Vector2(7, 7), 5.0, colour, true, -1.0, true))
	box.add_child(dot)


func _find_field(thing: Resource, property: StringName) -> void:
	# The page may only just have been built, and has no sizes yet
	await get_tree().process_frame
	await get_tree().process_frame
	for view in fields():
		if view.thing == thing and view.field.property == property:
			if not view.is_visible_in_tree():
				return
			if view is StoryLineView or view is StoryTextView or view is StoryNumberView:
				view.take_focus()
			_flash(view)
			_stay_with(view)


## Keeps something in view while the words above it find their final heights
func _stay_with(view: Control) -> void:
	for i in FRAMES_TO_SETTLE:
		if not is_instance_valid(view) or view.is_queued_for_deletion():
			return
		_bring_into_view(view)
		await get_tree().process_frame


## Scrolls no further than it takes to see something with a little room around it
func _bring_into_view(view: Control) -> void:
	if _scroll == null:
		return
	var seen := _scroll.get_global_rect()
	var area := view.get_global_rect()
	if area.position.y < seen.position.y + VIEW_EDGE:
		_scroll.scroll_vertical += roundi(area.position.y - seen.position.y - VIEW_EDGE)
	elif area.end.y > seen.end.y - VIEW_EDGE:
		_scroll.scroll_vertical += roundi(area.end.y - seen.end.y + VIEW_EDGE)


## Follows the writer's cursor from field to field with Tab. A click is already where it should be.
func _on_focus_changed(control: Control) -> void:
	if _scroll == null or not _scroll.is_ancestor_of(control):
		return
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		return
	var all: Node = control
	while all != _scroll and all is not StoryFieldView:
		all = all.get_parent()
	_bring_into_view(all as Control if all != _scroll else control)


func _flash(view: Control) -> void:
	view.modulate = Color(1.0, 0.75, 0.45)
	view.create_tween().tween_property(view, "modulate", Color.WHITE, 0.9)


func _put_scroll_back(at: int) -> void:
	await get_tree().process_frame
	_scroll.scroll_vertical = at
