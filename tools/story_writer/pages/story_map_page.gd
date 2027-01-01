@tool
class_name StoryMapPage
extends StoryPage

## The map, with the marks to see it before or after on the left and the picked thing under them

var board: StoryMapBoard

var _hint: Label
var _marks: HFlowContainer
var _form: VBoxContainer
var _title: Label


func open(thing: Resource, _inner: Resource = null, _property: StringName = &"") -> void:
	shown = thing
	board.is_placing = false
	board.selected = thing
	if thing != null:
		_show_as_when_there(thing)
	sync()
	if thing != null:
		board.look_at_thing.call_deferred(thing)


## Waits for a click on the map, and puts the open thing there
func start_placing() -> void:
	board.is_placing = true
	board.grab_focus()
	_show_hint()


func sync() -> void:
	super()
	_fill_marks()
	_show_hint()
	if shown != null:
		_title.text = StoryWorld.title_of(shown)
	board.queue_redraw()


func _sign() -> Array:
	var town := desk.world().town
	if shown is MapPatch and shown not in town.patches:
		shown = null
	elif shown is MapSpot and shown not in desk.world().spots():
		shown = null
	elif shown is TerrainArea and shown not in town.terrain.areas:
		shown = null
	board.selected = shown
	return [shown]


func _build() -> void:
	var side := StoryLook.panel(self, StoryLook.SIDE_PANEL)
	side.custom_minimum_size.x = LIST_WIDTH + 50.0
	_scroll = StoryLook.scroll(side)
	var box := StoryLook.box(_scroll, 10)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	StoryLook.label(box, "The map once this is done", CandlelitStyles.SOFT_LABEL)
	_marks = HFlowContainer.new()
	box.add_child(_marks)
	var row := StoryLook.box(box, 6, true)
	StoryLook.button(row, "At the start", _show_after.bind(false), StoryLook.ROW_BUTTON)
	StoryLook.button(row, "All of it", _show_after.bind(true), StoryLook.ROW_BUTTON)
	_form = StoryLook.box(StoryLook.panel(box, StoryLook.PAGE_PANEL), 10) as VBoxContainer
	var middle := StoryLook.box(self, 0)
	middle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bar := StoryLook.panel(middle, StoryLook.SIDE_PANEL)
	var top := StoryLook.box(bar, 8, true)
	_hint = StoryLook.short_label(top, "", CandlelitStyles.SOFT_LABEL)
	_hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	StoryLook.button(top, "New picture…", _ask_for_picture, StoryLook.ROW_BUTTON)
	StoryLook.button(top, "Whole map", func() -> void: board.show_all(), StoryLook.ROW_BUTTON)
	board = StoryMapBoard.new()
	board.desk = desk
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.add_child(board)
	board.picked.connect(_on_picked)
	board.moved.connect(_on_moved)


func _show_hint() -> void:
	if board.is_placing:
		_hint.text = "Click where it goes. Nobody can walk on red ground. Esc to stop."
	elif shown is MapPatch:
		_hint.text = "Drag it, or its corners to make it larger. Shift lets go of its proportions."
	elif shown != null:
		_hint.text = "Drag it anywhere, or nudge it with the arrow keys."
	else:
		_hint.text = "Click anything to change it. Drag the map to move it, wheel to zoom."


func _fill_marks() -> void:
	CandlelitStyles.clear(_marks)
	var marks := StoryMarks.all(desk.world())
	for mark in marks:
		var is_on := mark in board.finished
		var text := ("✓ " if is_on else "") + StoryMarks.words_of(mark)
		var chip := StoryLook.button(_marks, text, _toggle.bind(mark), StoryLook.DARK_CHIP_BUTTON)
		chip.toggle_mode = true
		chip.set_pressed_no_signal(is_on)
	if marks.is_empty():
		StoryLook.label(_marks, "Nothing gets done for good yet.", CandlelitStyles.SOFT_LABEL)


func _rebuild() -> void:
	CandlelitStyles.clear(_form)
	if shown == null:
		_list_everything()
		return
	StoryLook.label(_form, _kind_of(shown))
	_title = CandlelitStyles.add_text(_form, "", CandlelitStyles.INK_HEADING_LABEL)
	if shown is QuestDefinition:
		StoryLook.button(
			_form, "Write this quest", desk.go_to.bind(shown), CandlelitStyles.INK_BUTTON
		)
	else:
		_add_fields()
	if shown is not TerrainArea:
		StoryLook.button(
			_form, "Put it somewhere by clicking", start_placing, StoryLook.CHIP_BUTTON
		)
	if shown is MapPatch:
		var row := HFlowContainer.new()
		_form.add_child(row)
		var town := desk.world().town
		StoryLook.button(row, "To the front", desk.document.move.bind(town, &"patches", shown, 99))
		StoryLook.button(row, "To the back", desk.document.move.bind(town, &"patches", shown, -99))
		StoryLook.button(row, "Delete", _delete_picture)
	StoryLook.button(_form, "Back to the list", open.bind(null))


func _add_fields() -> void:
	for field in StoryFields.of(shown):
		if field.kind != StoryField.Kind.PLACE and field.kind != StoryField.Kind.ID:
			StoryFieldView.add(_form, desk, shown, field)
	StoryForm.add_fold(_form, desk, shown)


## With nothing picked: everything that isn't always there, which is easy to miss on the map
func _list_everything() -> void:
	StoryLook.label(_form, "Things that come and go", CandlelitStyles.INK_LABEL)
	var town := desk.world().town
	var things: Array[Resource] = []
	things.append_array(town.patches)
	things.append_array(town.terrain.areas)
	things.append_array(town.places)
	for thing in things:
		var waits: PackedStringArray = []
		for property in StoryMarks.WAITING:
			var mark: Variant = thing.get(property)
			if mark is StringName and mark != &"":
				var words := "gone after “%s”" if property == &"until_finished" else "from “%s” on"
				waits.append(words % StoryMarks.words_of(mark))
		if waits.is_empty():
			continue
		var text := "%s: %s" % [StoryWorld.title_of(thing), " and ".join(waits)]
		var line := StoryLook.button(_form, text, open.bind(thing))
		line.alignment = HORIZONTAL_ALIGNMENT_LEFT
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _kind_of(thing: Resource) -> String:
	if thing is QuestDefinition:
		return "Quest"
	if thing is PlaceDefinition:
		return "Place"
	if thing is StallSpot:
		return "Stall"
	return "Picture" if thing is MapPatch else "Ground"


func _toggle(mark: StringName) -> void:
	if mark in board.finished:
		board.finished.erase(mark)
	else:
		board.finished.append(mark)
	sync.call_deferred()


func _show_after(is_all: bool) -> void:
	board.finished.clear()
	if is_all:
		board.finished.append_array(StoryMarks.all(desk.world()))
	sync.call_deferred()


## Turns marks on or off so that something can be seen
func _show_as_when_there(thing: Resource) -> void:
	for property: StringName in [&"needs_finished", &"from_finished"]:
		var mark: Variant = thing.get(property)
		if mark is StringName and mark != &"" and mark not in board.finished:
			board.finished.append(mark)
	var until: Variant = thing.get(&"until_finished")
	if until is StringName:
		board.finished.erase(until)


func _on_picked(thing: Resource) -> void:
	shown = thing
	sync()


func _on_moved(thing: Resource, property: StringName, value: Variant) -> void:
	desk.document.set_value(thing, property, value, "Move")
	_show_hint()
	if thing is MapSpot and desk.checker.reach.is_blocked(value, board.finished):
		desk.told.emit("Nobody can walk there. Find a spot next to it.")


func _ask_for_picture() -> void:
	StoryPatchMaker.ask_when(desk, board.middle())


func _delete_picture() -> void:
	desk.document.remove(desk.world().town, &"patches", shown, "Delete picture")
	desk.told.emit("The picture is gone. Undo brings it back.")
