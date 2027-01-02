class_name DeskThing
extends VillageThing

## Something on the inspecting desk that can be dragged about. On the ledge it is small, and on the
## desk it lies open so that it can be read.

var small: Control
var large: Control
var is_open := false


func _init(new_small: Control, new_large: Control) -> void:
	super()
	small = new_small
	large = new_large
	can_be_dragged = true
	grows = false
	for form: Control in [small, large]:
		form.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(form)
	lay(false)


## Shows it open or small
func lay(opens: bool) -> void:
	is_open = opens
	small.visible = not opens
	large.visible = opens
	size = large.size if opens else small.size
	pivot_offset = size / 2.0
