class_name VillageThing
extends Control

## Something in a picture that can be picked, picked up, or given something: an order on the cord,
## a building, a sword on the counter. VillageCursor decides what the player does with it; this
## only shows it and passes it on.

signal picked
## Something the player was holding was let go of over this
signal given(thing: VillageThing)

const HOVER_SCALE := 1.05
const HOVER_LIGHT := Color(1.16, 1.13, 1.08)
const EASE_SECONDS := 0.12
const GLOW_STRENGTH := 0.9
const GLOW_SIZE := 1.6
const TAG_GAP := 6.0
const SCREEN_EDGE := 8.0

## What it is or what picking it does, shown beside it while the mouse is on it
var hint := ""
var is_enabled := true
## Whether it comes along with the mouse, to be given to something else
var can_be_held := false
## Only there to be given things. It can't be picked with empty hands.
var is_target_only := false
## Whether the hint goes above it instead of below
var has_hint_above := true
## For holding: what it can be given to
var targets: Array[VillageThing] = []

var _picture: TextureRect
var _tag: PanelContainer
var _easing: Tween
var _is_hovered := false


func _init(texture: Texture2D = null) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture = TextureRect.new()
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_picture)
	if texture != null:
		show_texture(texture)


func show_texture(texture: Texture2D, by: float = 1.0) -> void:
	_picture.texture = texture
	size = texture.get_size() * by
	pivot_offset = size / 2.0


## Puts the middle of its lower edge here, like something standing on a table
func stand_at(point: Vector2) -> void:
	position = point - Vector2(size.x / 2.0, size.y)


func set_dark(is_dark: bool) -> void:
	_picture.self_modulate = Color(0.55, 0.5, 0.68) if is_dark else Color.WHITE


func can_be_picked() -> bool:
	return is_enabled and is_visible_in_tree()


func is_under(point: Vector2) -> bool:
	return (
		can_be_picked()
		and Rect2(Vector2.ZERO, size).has_point(
			get_global_transform_with_canvas().affine_inverse() * point
		)
	)


func hover(is_hovered: bool) -> void:
	if _is_hovered == is_hovered:
		return
	_is_hovered = is_hovered
	z_index = 1 if is_hovered else 0
	_ease_to(HOVER_SCALE if is_hovered else 1.0, HOVER_LIGHT if is_hovered else Color.WHITE)
	show_hint(is_hovered)


func show_hint(is_shown: bool) -> void:
	if _tag != null:
		_tag.queue_free()
		_tag = null
	if is_shown and not hint.is_empty():
		_build_tag()


## Puts a note on it that is always there, such as a price or a count
func add_note(text: String, at: Vector2, font_size: int) -> Label:
	var out := CandlelitStyles.add_label(self, text)
	out.add_theme_font_size_override(&"font_size", font_size)
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	out.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	out.size = out.get_combined_minimum_size()
	out.position = at - out.size / 2.0
	return out


## Lights it from behind, for something enchanted
func add_glow(colour: Color) -> void:
	var fading := Gradient.new()
	fading.set_color(0, Color(colour, GLOW_STRENGTH))
	fading.set_color(1, Color(colour, 0.0))
	var round_light := GradientTexture2D.new()
	round_light.gradient = fading
	round_light.fill = GradientTexture2D.FILL_RADIAL
	round_light.fill_from = Vector2(0.5, 0.5)
	round_light.fill_to = Vector2(1.0, 0.5)
	var out := TextureRect.new()
	out.texture = round_light
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	out.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	out.size = Vector2.ONE * maxf(size.x, size.y) * GLOW_SIZE
	out.position = (size - out.size) / 2.0
	add_child(out)
	move_child(out, 0)


func _build_tag() -> void:
	_tag = PanelContainer.new()
	_tag.theme_type_variation = CandlelitStyles.SLIP_PANEL
	_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tag.top_level = true
	_tag.z_index = 20
	CandlelitStyles.add_label(_tag, hint, CandlelitStyles.INK_LABEL)
	add_child(_tag)
	_tag.reset_size()
	var box := get_global_rect()
	var at := Vector2(
		box.get_center().x - _tag.size.x / 2.0, box.position.y - _tag.size.y - TAG_GAP
	)
	if not has_hint_above or at.y < SCREEN_EDGE:
		at.y = box.end.y + TAG_GAP
	var most := get_viewport_rect().size - _tag.size - Vector2.ONE * SCREEN_EDGE
	_tag.global_position = at.clamp(Vector2.ONE * SCREEN_EDGE, most)


func _ease_to(new_scale: float, light: Color) -> void:
	if _easing != null:
		_easing.kill()
	_easing = create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_easing.tween_property(self, ^"scale", Vector2.ONE * new_scale, EASE_SECONDS)
	_easing.tween_property(_picture, ^"modulate", light, EASE_SECONDS)
