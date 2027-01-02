class_name VillageStage
extends Control

## One picture the player is in, such as the shop, the village or a place in it. It is painted for
## one size of screen and scaled as a whole, so everything stays where it was drawn.

## From the notebook: the player wants to save, change settings or leave
signal wants_menu

const PAINTED := Vector2(1920, 1080)
const PURSE_AT := Vector2(132, 1060)
const NOTEBOOK_AT := Vector2(340, 1052)
const OUTLINE := 12

var session: VillageSession

var _gold: Label
var _day: Label


func _init() -> void:
	size = PAINTED
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	get_parent_control().resized.connect(_fit)
	_fit()


func show_session(new_session: VillageSession) -> void:
	session = new_session


func refresh() -> void:
	if _gold != null:
		_gold.text = CandlelitStyles.number(session.run.gold)
	if _day != null:
		_day.text = "Day %d" % session.run.day


## The player picked a point with nothing on it
func pick_ground(_at: Vector2) -> void:
	pass


## The player took hold of something that can be dragged, here on the stage
func grab(_thing: VillageThing, _at: Vector2) -> void:
	pass


func drag_to(_at: Vector2) -> void:
	pass


func drop(_at: Vector2) -> void:
	pass


## Everything that can be picked now, the front last
func things() -> Array[VillageThing]:
	var out: Array[VillageThing] = []
	_collect(self, out)
	return out


func add_picture(texture: Texture2D, at: Vector2 = Vector2.ZERO) -> TextureRect:
	var out := TextureRect.new()
	out.texture = texture
	out.position = at
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(out)
	return out


func add_thing(texture: Texture2D, stands_at: Vector2, by: float = 1.0) -> VillageThing:
	var out := VillageThing.new()
	if texture != null:
		out.show_texture(texture, by)
	out.stand_at(stands_at)
	add_child(out)
	return out


## Shows what the player has in a corner: the purse with their gold, and the notebook
func add_keepsakes(art: ShopArt, notebook_at: Vector2 = NOTEBOOK_AT) -> void:
	var notebook := add_thing(art.notebook, notebook_at)
	notebook.hint = "Save, settings and leaving"
	notebook.picked.connect(wants_menu.emit)
	_day = write_on(notebook, "", Rect2(48, 34, 140, 76), 26)
	_day.rotation = -0.1
	add_purse(art, PURSE_AT)


func add_purse(art: ShopArt, at: Vector2) -> void:
	var purse := add_thing(art.purse, at)
	purse.hint = "What you have"
	_gold = write_on(purse, "", Rect2(30, 66, 110, 70), 36, CandlelitStyles.BRIGHT_GOLD)


## Lays things on a floor over each other by where they stand, the nearest last
static func sort_by_foot(floor_things: Control) -> void:
	var all := floor_things.get_children()
	all.sort_custom(func(a: VillageThing, b: VillageThing) -> bool: return a.foot().y < b.foot().y)
	for i in all.size():
		if all[i].get_index() != i:
			floor_things.move_child(all[i], i)


static func outline(label: Label) -> void:
	label.add_theme_constant_override(&"outline_size", OUTLINE)
	label.add_theme_color_override(&"font_outline_color", CandlelitStyles.INK)


## Writes on something drawn, inside a part of it, as large as fits
static func write_on(
	parent: Control, text: String, area: Rect2, font_size: int, colour: Color = CandlelitStyles.INK
) -> Label:
	var out := Label.new()
	out.text = text
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	out.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	out.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	out.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	out.add_theme_font_size_override(&"font_size", font_size)
	out.add_theme_color_override(&"font_color", colour)
	# Otherwise it grows to the height its words need when they wrap in no width at all
	out.clip_text = true
	parent.add_child(out)
	out.position = area.position
	out.size = area.size
	return out


func _fit() -> void:
	var room := get_parent_control().size
	var by := minf(room.x / PAINTED.x, room.y / PAINTED.y)
	scale = Vector2.ONE * by
	position = (room - PAINTED * by) / 2.0


func _collect(from: Node, out: Array[VillageThing]) -> void:
	for child in from.get_children():
		if child is VillageThing and child.can_be_picked() and not child.is_queued_for_deletion():
			out.append(child)
		_collect(child, out)
