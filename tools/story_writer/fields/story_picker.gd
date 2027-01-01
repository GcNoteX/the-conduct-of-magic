@tool
class_name StoryPicker
extends VBoxContainer

## A sheet of pictures or names to pick one from, with a field to search them. If something new is
## welcome too, the same field takes its name.

signal picked(what: Variant)
signal wrote_new(words: String)

const TILE := Vector2(150, 132)
const LARGE_TILE := Vector2(190, 210)
const PICTURE := Vector2(76, 76)
const LARGE_PICTURE := Vector2(160, 150)
const WIDTH := 880.0
const SMALLEST_HEIGHT := 240.0
const LARGEST_HEIGHT := 700.0
## For a list of names without pictures
const NAMES_HEIGHT := 380.0
const NOTHING_YET := "Nothing is called that yet. Press Enter to add it."
## Room for the title, the buttons and the edges of a sheet
const AROUND := 330.0

## For pictures that need a good look
var is_large := false
## What to say above the field if something new can be written there, or "" if it can't
var new_label := ""
## Options added from now on come under this heading
var heading := ""

var _desk: StoryDesk
var _title: String
## Each is [name, what, picture, note, heading]
var _options: Array[Array] = []
var _groups: VBoxContainer
var _search: LineEdit
var _new: Button


func _init(desk: StoryDesk, title: String) -> void:
	_desk = desk
	_title = title


func add_option(name: String, what: Variant, picture: Resource, note: String = "") -> void:
	_options.append([name, what, picture, note, heading])


func _ready() -> void:
	custom_minimum_size = Vector2(WIDTH, 0)
	add_theme_constant_override("separation", 12)
	var top := StoryLook.box(self, 12, true)
	StoryLook.label(top, _title, CandlelitStyles.INK_HEADING_LABEL)
	StoryLook.gap(top)
	if new_label.is_empty():
		_add_search(top)
		_search.size_flags_horizontal = Control.SIZE_SHRINK_END
		_search.custom_minimum_size.x = 260.0
	StoryLook.button(top, "Close", _desk.close_sheet)
	if not new_label.is_empty():
		StoryLook.label(self, new_label)
		var row := StoryLook.box(self, 8, true)
		_add_search(row)
		_new = StoryLook.button(row, "", _write_new, CandlelitStyles.GOLD_BUTTON)
	var scroll := StoryLook.scroll(self)
	var height := height_for(self)
	scroll.custom_minimum_size.y = height if _has_pictures() else minf(height, NAMES_HEIGHT)
	_groups = StoryLook.box(scroll, 10) as VBoxContainer
	_groups.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fill("")
	_search.grab_focus.call_deferred()


## How high the scrolling part of a sheet can be
static func height_for(sheet: Control) -> float:
	var room := sheet.get_viewport_rect().size.y - AROUND
	return clampf(room, SMALLEST_HEIGHT, LARGEST_HEIGHT)


## Draws a picture of something into a control: a person's face, goods, an enchantment or a file
static func show_picture(into: Control, thing: Resource) -> void:
	CandlelitStyles.clear(into)
	var picture: Control
	if thing is EnchantmentShape:
		# They glow, so they are drawn for a dark ground
		picture = Panel.new()
		picture.add_theme_stylebox_override(&"panel", StoryLook.flat(CandlelitStyles.DUSK, 6))
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		into.add_child(picture)
		var shape := ShapePreview.new(thing)
		picture.add_child(shape)
		shape.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, 0, 4)
	else:
		picture = CandlelitStyles.add_picture(into, _texture_of(thing), Vector2.ZERO)
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


static func _texture_of(thing: Resource) -> Texture2D:
	if thing is PersonDefinition:
		return thing.face if thing.face != null else thing.portrait
	if thing is GoodsDefinition:
		return thing.icon
	return thing as Texture2D


func _add_search(row: Node) -> void:
	_search = StoryLineView.add_line(row, _desk.document)
	_search.placeholder_text = (
		"Find…" if new_label.is_empty() else "Write a name, or find one below…"
	)
	_search.text_changed.connect(_fill)
	_search.text_submitted.connect(_on_submitted)


func _write_new() -> void:
	var words := StoryTyping.curl_quotes(_search.text.strip_edges())
	_desk.close_sheet()
	wrote_new.emit(words)


func _fill(words: String) -> void:
	CandlelitStyles.clear(_groups)
	var grid: HFlowContainer = null
	var last := ""
	for option in _shown(words):
		if grid == null or option[4] != last:
			last = option[4]
			if not last.is_empty():
				StoryLook.label(_groups, last)
			grid = HFlowContainer.new()
			_groups.add_child(grid)
		_add_tile(grid, option)
	if _new != null:
		_show_new(words.strip_edges())


## The button next to the field says exactly what it would add
func _show_new(words: String) -> void:
	_new.disabled = words.is_empty() or _same_as(words) != null
	_new.text = "Add" if _new.disabled else "Add “%s”" % words
	if _is_nothing_shown() and not _new.disabled:
		StoryLook.label(_groups, NOTHING_YET, CandlelitStyles.INK_LABEL)


func _is_nothing_shown() -> bool:
	return _shown(_search.text).is_empty()


## The option that is called exactly this, or null
func _same_as(words: String) -> Variant:
	for option in _options:
		if String(option[0]).to_lower() == words.to_lower():
			return option
	return null


func _shown(words: String) -> Array[Array]:
	var wanted := words.strip_edges().to_lower()
	return _options.filter(
		func(o: Array) -> bool:
			return wanted.is_empty() or wanted in ("%s %s" % [o[0], o[3]]).to_lower()
	)


func _has_pictures() -> bool:
	return _options.any(func(o: Array) -> bool: return o[2] != null)


func _add_tile(grid: Node, option: Array) -> void:
	var tile := StoryLook.button(grid, "", _pick.bind(option[1]), StoryLook.CHIP_BUTTON)
	tile.custom_minimum_size = LARGE_TILE if is_large else TILE
	if not _has_pictures():
		tile.custom_minimum_size = Vector2(205, 58)
	tile.tooltip_text = option[3]
	var box := StoryLook.box(tile, 2)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, 0, 6)
	if option[2] != null:
		var picture := Control.new()
		picture.custom_minimum_size = LARGE_PICTURE if is_large else PICTURE
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(picture)
		show_picture(picture, option[2])
	for line: Array in [[option[0], CandlelitStyles.INK_LABEL], [option[3], &""]]:
		if String(line[0]).is_empty():
			continue
		var variation: StringName = line[1] if line[1] != &"" else StoryLook.SMALL_INK_LABEL
		var words := StoryLook.short_label(box, line[0], variation)
		words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _pick(what: Variant) -> void:
	_desk.close_sheet()
	picked.emit(what)


func _on_submitted(words: String) -> void:
	var shown := _shown(words)
	var same: Variant = _same_as(words.strip_edges())
	if same != null:
		_pick(same[1])
	elif shown.size() == 1 or (not words.is_empty() and not shown.is_empty()):
		_pick(shown[0][1])
	elif _new != null and not _new.disabled:
		_write_new()
