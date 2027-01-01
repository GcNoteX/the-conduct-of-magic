@tool
class_name NodeButton
extends Button

## A button with a picture of a kind of node, as it looks on the binding. Null is any kind.

const PICTURE := 46.0

var type: NodeType


func _init(new_type: NodeType, with_name: bool = true) -> void:
	type = new_type
	theme_type_variation = WorkshopStyle.PICK_BUTTON
	toggle_mode = true
	focus_mode = Control.FOCUS_NONE
	var label := name_of(type)
	tooltip_text = label
	custom_minimum_size = WorkshopStyle.size(PICTURE + 14, PICTURE)
	if with_name:
		text = label


func _ready() -> void:
	if text.is_empty():
		return
	# Leaves room on the left for the picture
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed"]:
		var box := get_theme_stylebox(state).duplicate() as StyleBox
		box.content_margin_left = WorkshopStyle.px(PICTURE + 12)
		add_theme_stylebox_override(state, box)


static func name_of(node_type: NodeType) -> String:
	return "Anything" if node_type == null else node_type.display_name


func _draw() -> void:
	var middle := Vector2(WorkshopStyle.px(PICTURE * 0.5 + 8), size.y / 2.0)
	if text.is_empty():
		middle.x = size.x / 2.0
	var painter := EnchantmentPainter.new(self, middle, WorkshopStyle.px(PICTURE) * 2.3)
	if type == null:
		painter.any_node(Vector2i.ZERO)
	else:
		painter.node(Vector2i.ZERO, type)
