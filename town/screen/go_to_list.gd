class_name GoToList
extends PanelContainer

## Everywhere the player can walk to by name, with what the walk takes. It always has the same
## order, so nothing is somewhere else the next time. It opens above the small buttons of the map.

signal picked(spot: MapSpot)

const WIDTH := 430.0
const MOST_HEIGHT := 560.0
const NOTE_MARGIN := 12.0
const HERE := "You’re here"
const BLOCKED := "No way there yet"

var _rows: VBoxContainer
var _scroll: ScrollContainer


func _ready() -> void:
	mouse_force_pass_scroll_events = false
	custom_minimum_size.x = WIDTH
	var box := VBoxContainer.new()
	add_child(box)
	CandlelitStyles.add_label(box, "Go to", CandlelitStyles.HEADING_LABEL)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.mouse_force_pass_scroll_events = false
	box.add_child(_scroll)
	_rows = VBoxContainer.new()
	_rows.add_theme_constant_override("separation", 6)
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_rows)


## Lists the places, then the stalls, then the people in the order the player met them
func open(session: TownSession) -> void:
	CandlelitStyles.clear(_rows)
	var spots: Array[MapSpot] = []
	spots.append_array(session.places())
	spots.append_array(session.town.stalls)
	for quest in session.quests.met_quests():
		if not session.quests.is_done(quest):
			spots.append(quest)
	for spot in spots:
		_add_row(session, spot, session.route_to(spot))
	_scroll.custom_minimum_size.y = minf(_rows.get_combined_minimum_size().y, MOST_HEIGHT)
	# Back to nothing, to grow up and to the left from its corner
	offset_left = offset_right
	offset_top = offset_bottom


func _add_row(session: TownSession, spot: MapSpot, route: TownRoute) -> void:
	var button := CandlelitStyles.add_button(
		_rows, name_of(spot), picked.emit.bind(spot), CandlelitStyles.SMALL_BUTTON
	)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.disabled = route == null
	var words := HERE
	if route == null:
		words = BLOCKED
	elif not session.is_at(spot.position):
		var minutes := route.total_minutes()
		words = (
			"%s, %d energy"
			% [TownClock.span_text(minutes), ceili(session.travel.energy_for(minutes))]
		)
	var note := CandlelitStyles.add_label(button, words, CandlelitStyles.SOFT_LABEL)
	note.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	note.offset_right = -NOTE_MARGIN
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


static func name_of(spot: MapSpot) -> String:
	if spot is QuestDefinition:
		return (spot as QuestDefinition).person.display_name
	return spot.get(&"display_name")
