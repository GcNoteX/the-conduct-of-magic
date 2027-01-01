@tool
class_name ShapePreview
extends Control

## A small picture of one enchantment, finished, to copy from. The nodes are drawn larger than on
## the board, so it stays clear which types it needs.

const NODE_SIZE := 1.5
## Kept free around the nodes and past the flourishes, in threads
const ROOM := 0.3
const GLOW := 0.2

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
	var cells := p.cells()
	var box := Rect2(Binding.to_point(cells[0]), Vector2.ZERO)
	for cell in cells:
		box = box.expand(Binding.to_point(cell))
	box = box.grow(ROOM)
	var painter := EnchantmentPainter.new(self, Vector2.ZERO, 1.0)
	if shape.end_art != null:
		# The flourishes at loose ends reach furthest out, and mustn't cross the card's edge
		for at in painter.endings(p, cells, {}, 1.0):
			for line in shape.end_art.strokes:
				for point in at * line:
					box = box.expand(point + (point - at.origin).normalized() * GLOW)
	painter.unit = minf(size.x / maxf(box.size.x, 2.6), size.y / maxf(box.size.y, 2.2))
	painter.middle = size / 2.0 - box.get_center() * painter.unit
	painter.enchantment(p)
	for i in cells.size():
		painter.node(cells[i], shape.types[i], 1.0, NODE_SIZE)
