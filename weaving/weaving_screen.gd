class_name WeavingScreen
extends Control
## The weaving step, shown over the table's board while the open item has no map yet: the item's
## silhouette in the mind's eye, with its cells at the chosen resolution. Click a cell to place a
## magic node there and click it again to remove it; Suggest fills the free slots, and Seal hands
## the finished map up to the table. Like the board, it decides input itself (see Weaver for the
## rules).

signal sealed(map: HexMapDefinition)
signal message(text: String)

const RESOLUTIONS: Array[WeaveResolution] = [
	preload("res://weaving/resolutions/coarse.tres"),
	preload("res://weaving/resolutions/even.tres"),
	preload("res://weaving/resolutions/fine.tres"),
]
## The resolution a fresh weave starts at
const START_RESOLUTION := 1
## As wide as the table's sidebar, so the item sits in the same place while weaving and carving
const PANEL_WIDTH := CollapsibleSidebar.WIDTH + CollapsibleSidebar.HANDLE_WIDTH
## Space left around the silhouette, as a share of the drawing area
const FIT_MARGIN := 0.08
const COLOR_BACKGROUND := Color("0b0a14")
const COLOR_SILHOUETTE_FILL := Color("201b48")
const COLOR_SILHOUETTE_RIM := Color("6b5fd0")
const SILHOUETTE_RIM_PX := 2
const COLOR_CELL_EDGE := Color("352f7a")
## The border round the chosen resolution
const COLOR_CHOSEN := Color("e8c070")
const COLOR_HOVER_OK := Color(0.55, 0.95, 0.8, 0.5)
const COLOR_HOVER_BLOCKED := Color(0.95, 0.4, 0.45, 0.45)
const COLOR_NODE_PLATE := Color("15122b")
const COLOR_NODE_EDGE := Color("a99cf0")
const COLOR_TEXT := Color("d8d2f4")
const COLOR_FULL := Color("f2c35c")
const HELP := (
	"Click a cell to place a magic node, and click it again to remove it. Nodes need a free "
	+ "cell between them. A finer resolution gives more cells and more nodes, but longer lines."
)

## Art for a placed magic node, drawn for a hex of BoardSkin.ART_HEX_SIZE pixels. Empty draws a
## carved rune plate.
@export var node_art: Texture2D = preload("res://art/minds_eye/weaving/node_placed.png")
## Art over the hovered cell when a node can go there, and when it can't. Empty draws a tinted hex.
@export var hover_allowed_art: Texture2D = preload("res://art/minds_eye/weaving/hover_allowed.png")
@export var hover_blocked_art: Texture2D = preload("res://art/minds_eye/weaving/hover_blocked.png")
## Icons on the resolution buttons, in RESOLUTIONS order
@export var resolution_icons: Array[Texture2D] = [
	preload("res://art/minds_eye/weaving/resolution_coarse.png"),
	preload("res://art/minds_eye/weaving/resolution_even.png"),
	preload("res://art/minds_eye/weaving/resolution_fine.png"),
]

var weaver: Weaver
## The board's magic node tiles, one per rune kind in RuneSet.Rune order. When set, a placed node
## is drawn as the tile it becomes on the board, for the item's rune; else as `node_art`.
var node_tiles: Array[Texture2D] = []
## The enchantments Suggest makes room for: the customer's, or else every one the player knows
var enchantments: Array[Enchantment] = []
## Materials Suggest checks its layout with by carving the customer's enchantments on a copy of the
## item; empty for an item no customer is waiting on, which Suggest doesn't check
var check_materials: Array[EnchantmentMaterialDefinition] = []

var _rng := RandomNumberGenerator.new()

var _canvas: Control
var _silhouette: SilhouetteBackdrop
var _grid: Node2D  ## The cells' lines, clipped to the silhouette
var _rim: SilhouetteBackdrop  ## The silhouette's rim again, over the grid
var _title: Label
var _count: Label
var _hint: Label
var _seal_button: Button
var _resolution_buttons: Array[Button] = []
var _hover := Vector2i.ZERO
var _hovering := false
## Silhouette pixels to canvas pixels
var _scale := 1.0
var _offset := Vector2.ZERO


func _ready() -> void:
	_build_ui()


## Starts weaving `def`, with Suggest making room for `wanted`. Re-weaving passes the old map, so
## the weave starts from its resolution and nodes.
func open(
	def: EnchantableItemDefinition,
	wanted: Array[Enchantment] = [],
	previous: HexMapDefinition = null,
	materials: Array[EnchantmentMaterialDefinition] = [],
) -> void:
	enchantments = wanted
	check_materials = materials
	var start := RESOLUTIONS[START_RESOLUTION]
	if previous:
		for r in RESOLUTIONS:
			if r.display_name == previous.resolution_name:
				start = r
	weaver = Weaver.new(def, start)
	if previous:
		for n in previous.get_magic_nodes():
			weaver.toggle(n)
	_title.text = def.display_name
	_refresh()


func set_resolution(index: int) -> void:
	if weaver == null:
		return
	var before := weaver.nodes.size()
	weaver.set_resolution(RESOLUTIONS[index])
	if weaver.nodes.size() < before:
		message.emit("Some magic nodes didn't fit the new grid and were taken off.")
	_refresh()


func suggest() -> void:
	if check_materials.is_empty() or enchantments.is_empty():
		weaver.suggest(enchantments)
		_refresh()
		return
	var carved := weaver.suggest_checked(enchantments, check_materials, _rng)
	if carved < enchantments.size():
		message.emit(
			(
				(
					"Suggest found room for %d of the %d enchantments asked for. A finer resolution"
					+ " gives more room."
				)
				% [carved, enchantments.size()]
			)
		)
	_refresh()


func clear() -> void:
	weaver.clear()
	_refresh()


## Seals the weave and hands its map up; returns why it can't be sealed, or ""
func seal() -> String:
	var reason := weaver.check_seal()
	if reason != "":
		message.emit(reason)
		return reason
	sealed.emit(weaver.to_map())
	return ""


## The cell under a point on the canvas
func cell_at(canvas_pos: Vector2) -> Vector2i:
	return Hex.from_pixel((canvas_pos - _offset) / _scale - weaver.origin(), weaver.hex_size())


func _refresh() -> void:
	var index := RESOLUTIONS.find(weaver.resolution)
	for i in _resolution_buttons.size():
		_resolution_buttons[i].set_pressed_no_signal(i == index)
	var full := weaver.nodes.size() >= weaver.node_cap()
	_count.text = (
		"Magic nodes: %d of %d%s"
		% [weaver.nodes.size(), weaver.node_cap(), "  (full)" if full else ""]
	)
	_count.add_theme_color_override("font_color", COLOR_FULL if full else COLOR_TEXT)
	_seal_button.disabled = weaver.check_seal() != ""
	_hint.text = "%d cells at %s." % [weaver.get_cells().size(), weaver.resolution.display_name]
	_update_silhouette()


func _on_canvas_input(event: InputEvent) -> void:
	if weaver == null:
		return
	if event is InputEventMouseMotion:
		var c := cell_at(event.position)
		if c != _hover or not _hovering:
			_hover = c
			_hovering = true
			_canvas.queue_redraw()
	elif event is InputEventMouseButton and event.pressed:
		var c := cell_at(event.position)
		if event.button_index == MOUSE_BUTTON_LEFT:
			var reason := weaver.toggle(c)
			if reason != "":
				message.emit(reason)
			_refresh()
		elif event.button_index == MOUSE_BUTTON_RIGHT and c in weaver.nodes:
			weaver.toggle(c)
			_refresh()


func _on_canvas_mouse_exited() -> void:
	_hovering = false
	_canvas.queue_redraw()


func _fit() -> void:
	var img_size := weaver.definition.silhouette.get_size()
	var area := _canvas.size * (1.0 - FIT_MARGIN * 2.0)
	var k := minf(area.x / img_size.x, area.y / img_size.y)
	# Any scale stays crisp: the silhouette is resized to its exact pixels
	_scale = k
	_offset = ((_canvas.size - img_size * _scale) / 2.0).floor()


func _cell_centre(c: Vector2i) -> Vector2:
	return _offset + (weaver.origin() + Hex.to_pixel(c, weaver.hex_size())) * _scale


func _draw_canvas() -> void:
	if weaver == null:
		return
	_fit()
	var hs := weaver.hex_size() * _scale
	if _hovering and weaver.has_cell(_hover) and _hover not in weaver.nodes:
		var ok := weaver.check_node(_hover) == ""
		var art := hover_allowed_art if ok else hover_blocked_art
		if art:
			_draw_art(art, _cell_centre(_hover), hs)
		else:
			_canvas.draw_colored_polygon(
				Hex.corners(_cell_centre(_hover), hs * 0.9),
				COLOR_HOVER_OK if ok else COLOR_HOVER_BLOCKED
			)
	for n in weaver.nodes:
		_draw_node(_cell_centre(n), hs)


## The cells' lines, drawn inside the silhouette like a grid ruled into an outline
func _draw_grid() -> void:
	if weaver == null:
		return
	var hs := weaver.hex_size() * _scale
	for c in weaver.get_cells():
		var pts := Hex.corners(_cell_centre(c), hs)
		pts.append(pts[0])
		_grid.draw_polyline(pts, COLOR_CELL_EDGE, 1.0)


## A placed magic node: the node art, or a carved plate with the item's rune on it
func _draw_node(centre: Vector2, hs: float) -> void:
	var rune := weaver.definition.weave_rune
	if rune < node_tiles.size() and node_tiles[rune]:
		_draw_art(node_tiles[rune], centre, hs)
		return
	if node_art:
		_draw_art(node_art, centre, hs)
		return
	_canvas.draw_colored_polygon(Hex.corners(centre, hs * 0.95), COLOR_NODE_PLATE)
	var edge := Hex.corners(centre, hs * 0.95)
	edge.append(edge[0])
	_canvas.draw_polyline(edge, COLOR_NODE_EDGE, maxf(1.0, hs * 0.08))
	var col: Color = BoardView.RUNE_COLORS[weaver.definition.weave_rune]
	var w := maxf(1.0, hs * 0.12)
	for stroke in RuneGlyph.strokes(weaver.definition.weave_rune):
		_canvas.draw_line(centre + stroke[0] * hs * 0.6, centre + stroke[1] * hs * 0.6, col, w)


## `art`, drawn for a hex of BoardSkin.ART_HEX_SIZE pixels, centred on a hex of `hs` pixels
func _draw_art(art: Texture2D, centre: Vector2, hs: float) -> void:
	var half := art.get_size() * (hs / BoardSkin.ART_HEX_SIZE) / 2.0
	_canvas.draw_texture_rect(art, Rect2(centre - half, half * 2.0), false)


func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.add_theme_constant_override("separation", 0)
	add_child(row)

	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = PANEL_WIDTH
	# The theme's panel, as the table's sidebar has, so weaving and inscribing look like one place
	row.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	_title = _label(v, "", 30)
	_title.add_theme_color_override("font_color", COLOR_FULL)
	_label(v, "Weaving", 18)
	_label(v, "Resolution", 18)
	var res_row := HBoxContainer.new()
	v.add_child(res_row)
	var group := ButtonGroup.new()
	for i in RESOLUTIONS.size():
		var b := Button.new()
		b.text = RESOLUTIONS[i].display_name
		if i < resolution_icons.size():
			b.icon = resolution_icons[i]
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
			b.expand_icon = false
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(set_resolution.bind(i))
		res_row.add_child(b)
		# The chosen one gets a gold border, keeping the usual padding so its icon doesn't move
		var normal := b.get_theme_stylebox("normal")
		var chosen := StyleBoxFlat.new()
		chosen.bg_color = Color("2a2550")
		chosen.border_color = COLOR_CHOSEN
		chosen.set_border_width_all(2)
		chosen.set_corner_radius_all(4)
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
			chosen.set_content_margin(side, normal.get_content_margin(side))
		b.add_theme_stylebox_override("pressed", chosen)
		b.add_theme_stylebox_override("hover_pressed", chosen)
		b.add_theme_color_override("font_pressed_color", COLOR_CHOSEN)
		_resolution_buttons.append(b)
	_count = _label(v, "", 18)
	_button(v, "Suggest nodes", suggest)
	_button(v, "Clear nodes", clear)
	_seal_button = _button(v, "Seal the weave", func() -> void: seal())
	_seal_button.custom_minimum_size.y = 48
	_hint = _label(v, "", 16)
	var help := _label(v, HELP, 16)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	_canvas = Control.new()
	_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_canvas.clip_contents = true
	_canvas.draw.connect(_draw_canvas)
	_canvas.gui_input.connect(_on_canvas_input)
	_canvas.mouse_exited.connect(_on_canvas_mouse_exited)
	_canvas.resized.connect(_update_silhouette)
	row.add_child(_canvas)
	# Drawn behind the cells, in this order: the background, then the item's silhouette
	var background := ColorRect.new()
	background.color = COLOR_BACKGROUND
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.show_behind_parent = true
	_canvas.add_child(background)
	_silhouette = SilhouetteBackdrop.new()
	_silhouette.show_behind_parent = true
	_silhouette.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	_canvas.add_child(_silhouette)
	_grid = Node2D.new()
	_grid.draw.connect(_draw_grid)
	_silhouette.add_child(_grid)
	_rim = SilhouetteBackdrop.new()
	_rim.show_behind_parent = true
	_canvas.add_child(_rim)


func _update_silhouette() -> void:
	_canvas.queue_redraw()
	if weaver == null:
		return
	_fit()
	var tex := weaver.definition.silhouette
	var rect := Rect2(_offset, tex.get_size() * _scale)
	_silhouette.show_silhouette(
		tex, rect, COLOR_SILHOUETTE_FILL, COLOR_SILHOUETTE_RIM, SILHOUETTE_RIM_PX
	)
	_rim.show_silhouette(tex, rect, Color.TRANSPARENT, COLOR_SILHOUETTE_RIM, SILHOUETTE_RIM_PX)
	_grid.queue_redraw()


func _label(parent: Control, text: String, font_size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", COLOR_TEXT)
	parent.add_child(l)
	return l


func _button(parent: Control, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	parent.add_child(b)
	return b
