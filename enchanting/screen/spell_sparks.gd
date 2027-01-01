class_name SpellSparks
extends Node2D

## Sparks thrown out from the middle of an enchantment as it lights up, with a few at its nodes.
## One thread is UNIT long here, and whoever owns it scales it to fit.

const UNIT := 100.0
const FROM_MIDDLE := 34
const PER_NODE := 4
const SECONDS := 0.95
const SPARK_PIXELS := 24


func burst(p: PlacedEnchantment) -> void:
	var middle := Vector2.ZERO
	var cells := p.cells()
	for cell in cells:
		middle += Binding.to_point(cell) / cells.size()
	_throw(middle * UNIT, FROM_MIDDLE, 2.3 * UNIT, p.shape)
	for cell in cells:
		_throw(Binding.to_point(cell) * UNIT, PER_NODE, 0.7 * UNIT, p.shape)


func stop() -> void:
	for child in get_children():
		child.queue_free()


func _throw(at: Vector2, amount: int, speed: float, shape: EnchantmentShape) -> void:
	var out := CPUParticles2D.new()
	out.position = at
	out.local_coords = true
	out.amount = amount
	out.lifetime = SECONDS
	out.one_shot = true
	out.explosiveness = 0.9
	out.texture = _spark()
	out.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE_SURFACE
	out.emission_sphere_radius = 0.2 * UNIT
	out.direction = Vector2.UP
	out.spread = 180.0
	out.gravity = Vector2(0.0, -0.25 * UNIT)
	out.initial_velocity_min = speed * 0.35
	out.initial_velocity_max = speed
	out.damping_min = speed * 0.9
	out.damping_max = speed * 1.1
	out.scale_amount_min = UNIT * 0.05 / SPARK_PIXELS
	out.scale_amount_max = UNIT * 0.16 / SPARK_PIXELS
	var fade := Gradient.new()
	fade.set_color(0, shape.glow)
	fade.set_color(1, Color(shape.colour, 0.0))
	fade.add_point(0.5, shape.colour)
	out.color_ramp = fade
	out.finished.connect(out.queue_free)
	add_child(out)
	out.emitting = true


static func _spark() -> GradientTexture2D:
	var fade := Gradient.new()
	fade.set_color(0, Color.WHITE)
	fade.set_color(1, Color(1, 1, 1, 0))
	var out := GradientTexture2D.new()
	out.gradient = fade
	out.width = SPARK_PIXELS
	out.height = SPARK_PIXELS
	out.fill = GradientTexture2D.FILL_RADIAL
	out.fill_from = Vector2(0.5, 0.5)
	out.fill_to = Vector2(1.0, 0.5)
	return out
