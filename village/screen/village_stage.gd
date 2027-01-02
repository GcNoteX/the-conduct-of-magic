class_name VillageStage
extends Control

## One picture the player is in, such as the shop, the village or a place in it. It is painted for
## one size of screen and scaled as a whole, so everything stays where it was drawn.

const PAINTED := Vector2(1920, 1080)

var session: VillageSession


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
