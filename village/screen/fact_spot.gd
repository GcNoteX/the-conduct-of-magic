class_name FactSpot
extends VillageThing

## Something on the inspecting desk that can be compared with something else, such as what somebody
## asks for or a rule. It only shows while the player compares.

const FRAME := 4.0
const FRAME_COLOUR := CandlelitStyles.BRIGHT_GOLD
const CHOSEN_COLOUR := Color("c8301e")
const CHOSEN_FILL := 0.16

var fact: OrderRule.Fact
## The page of the rulebook it is on, or -1
var page := -1
var is_chosen := false:
	set(value):
		is_chosen = value
		queue_redraw()


func _init(new_fact: OrderRule.Fact, area: Rect2, new_page: int = -1) -> void:
	super()
	fact = new_fact
	page = new_page
	position = area.position
	size = area.size
	grows = false
	is_enabled = false
	hide()


func _draw() -> void:
	var box := Rect2(Vector2.ZERO, size)
	if is_chosen:
		draw_rect(box, Color(CHOSEN_COLOUR, CHOSEN_FILL))
	draw_rect(box, CHOSEN_COLOUR if is_chosen else FRAME_COLOUR, false, FRAME)


func is_of_use() -> bool:
	return true


func show_frame(is_shown: bool) -> void:
	is_enabled = is_shown
	visible = is_shown
	is_chosen = false
