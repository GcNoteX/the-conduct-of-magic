class_name EnchantmentLayer
extends Control

## One finished enchantment on a BindingView. It is drawn again only when its size, its growth or
## the way its loose ends turn has changed, because its art takes a few milliseconds.

var _placed: PlacedEnchantment
var _unit := 0.0
var _grown := 1.0
var _taken: Dictionary[Vector4i, bool] = {}
var _ends: Array[Transform2D] = []


func _init(placed: PlacedEnchantment) -> void:
	_placed = placed
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func show_as(unit: float, grown: float, taken: Dictionary[Vector4i, bool]) -> void:
	var ends := _painter().endings(_placed, _placed.cells(), taken, 1.0)
	if unit == _unit and grown == _grown and ends == _ends:
		return
	_unit = unit
	_grown = grown
	_taken = taken
	_ends = ends
	queue_redraw()


func _draw() -> void:
	_painter().enchantment(_placed, _grown, _taken)


func _painter() -> EnchantmentPainter:
	return EnchantmentPainter.new(self, Vector2.ZERO, _unit)
