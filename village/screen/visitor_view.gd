class_name VisitorView
extends Control

## Somebody: a visitor put together from a body and a head, or one of the village's own people in
## one piece. They are drawn large, or small and full length. They breathe, move their head as they
## speak, and hop along when they walk. Its own position is the ground between their feet.

const COME_SECONDS := 0.45
const HIDDEN := Vector2(-170, 60)
const BREATH_SECONDS := 3.4
const BREATH := 0.008
const SWAY := 0.018
const TALK_SECONDS := 0.9
const TALK_SPEED := 17.0
const TALK_TILT := 0.05
const HOP_SPEED := 11.0
const HOP := 16.0
const HOP_TILT := 0.035

var is_walking := false
var faces_left := false:
	set(value):
		faces_left = value
		_turn()

## Whether this is the small drawing of their whole self, which looks to the left
var _is_small := false
var _figure := Control.new()
var _body := TextureRect.new()
var _neck := Control.new()
var _head := TextureRect.new()
var _moving: Tween
var _time := 0.0
var _talk_left := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_figure)
	_figure.add_child(_body)
	_figure.add_child(_neck)
	_neck.add_child(_head)
	for part: Control in [_figure, _body, _neck, _head]:
		part.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()


func _process(delta: float) -> void:
	if not visible:
		return
	_time += delta
	var breath := sin(_time * TAU / BREATH_SECONDS)
	_body.scale = Vector2(1.0 - breath * BREATH / 2.0, 1.0 + breath * BREATH)
	_neck.rotation = sin(_time * TAU / BREATH_SECONDS / 1.7) * SWAY
	if _talk_left > 0.0:
		_talk_left -= delta
		_neck.rotation += sin(_time * TALK_SPEED) * TALK_TILT * _talk_left / TALK_SECONDS
	if is_walking:
		_figure.position.y = -absf(sin(_time * HOP_SPEED)) * HOP
		_figure.rotation = sin(_time * HOP_SPEED) * HOP_TILT
	elif _figure.rotation != 0.0:
		_figure.position.y = 0.0
		_figure.rotation = 0.0


## Puts them together small and full length, for walking about
func show_small_look(look: VisitorLook) -> void:
	_is_small = true
	_place(_body, look.body.small_drawing(look.skin, look.clothes), look.body.small_offset)
	_place(_head, look.head.small_drawing(look.skin, look.hair), look.head.small_offset)
	_neck.position = Vector2(0.0, -look.body.small_neck)
	_head.show()
	_turn()


func show_small_person(person: PersonDefinition) -> void:
	_is_small = true
	_place(_body, person.standing, person.standing_offset)
	_head.hide()
	_turn()


func show_look(look: VisitorLook) -> void:
	_place(_body, look.body.drawing(look.skin, look.clothes), look.body.offset)
	_place(_head, look.head.drawing(look.skin, look.hair), look.head.offset)
	_neck.position = Vector2(0.0, -look.body.neck)
	_head.show()


func show_person(person: PersonDefinition) -> void:
	var texture := person.figure
	_place(_body, texture, Vector2(-texture.get_width() / 2.0, -texture.get_height() + 8.0))
	_head.hide()


## How tall they are, from the ground to the top of their head
func height() -> float:
	if _head.visible:
		return -_neck.position.y - _head.position.y
	return -_body.position.y


func width() -> float:
	return _body.size.x


func talk() -> void:
	_talk_left = TALK_SECONDS


func come() -> void:
	show()
	if _moving != null:
		_moving.kill()
	_moving = create_tween()
	_figure.position = HIDDEN
	_figure.modulate.a = 0.0
	_moving.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_moving.tween_property(_figure, ^"position", Vector2.ZERO, COME_SECONDS)
	_moving.parallel().tween_property(_figure, ^"modulate:a", 1.0, COME_SECONDS / 2.0)
	talk()


func _turn() -> void:
	_figure.scale.x = 1.0 if faces_left == _is_small else -1.0


func _place(part: TextureRect, texture: Texture2D, offset: Vector2) -> void:
	part.texture = texture
	part.size = texture.get_size()
	part.position = offset
	# Grows from where it meets what is below it
	part.pivot_offset = -offset
