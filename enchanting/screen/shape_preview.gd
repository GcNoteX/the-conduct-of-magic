@tool
class_name ShapePreview
extends Control

## A small picture of one enchantment, finished, to copy from

var shape: EnchantmentShape
## Which of the 12 ways it is laid
var turn := 0:
	set(value):
		turn = value
		queue_redraw()


func _init(new_shape: EnchantmentShape) -> void:
	shape = new_shape
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if shape.cells.is_empty():
		return
	var p := PlacedEnchantment.create(shape, turn, Vector2i.ZERO)
	var box := Rect2(Binding.to_point(p.cells()[0]), Vector2.ZERO)
	for cell in p.cells():
		box = box.expand(Binding.to_point(cell))
	box = box.grow(0.62)
	var unit := minf(size.x / maxf(box.size.x, 2.6), size.y / maxf(box.size.y, 2.2))
	var painter := EnchantmentPainter.new(self, size / 2.0 - box.get_center() * unit, unit)
	painter.enchantment(p)
