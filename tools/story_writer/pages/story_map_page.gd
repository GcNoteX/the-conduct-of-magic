@tool
class_name StoryMapPage
extends StoryPage

## The map, with the marks to see it before or after on the left and the picked thing under them

signal wants_try(spot: MapSpot)

## Wide enough for what a place sells, with its prices
const SIDE_WIDTH := 470.0
const NOBODY_COMES := "Nobody yet. Open somebody under Visitors, and pick it at “Comes to”."

var board: StoryMapBoard

var _side: PanelContainer
var _hint: Label
var _marks: HFlowContainer
var _form: VBoxContainer
var _title: Label
## What is wrong with where it is
var _where: Label
## The marks there were when the map was last brought up to date
var _known_marks: Array[StringName] = []


func open(thing: Resource, inner: Resource = null, property: StringName = &"") -> void:
	if thing is TownDefinition or thing is MapTerrain:
		thing = null
	# The map stays put while only a field of the open thing is looked for
	var is_moving := thing != shown or property == &""
	if thing != shown:
		_scroll.scroll_vertical = 0
	shown = thing
	board.is_placing = false
	board.selected = thing
	if thing != null:
		_show_as_when_there(thing)
	sync()
	if thing == null:
		return
	if is_moving:
		board.look_at_thing.call_deferred(thing)
	if property != &"":
		_find_field.call_deferred(inner if inner != null else thing, property)


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and _side != null:
		_side.custom_minimum_size.x = SIDE_WIDTH * StoryLook.scale_of(self)
		if is_visible_in_tree():
			sync.call_deferred()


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


func sync_problems() -> void:
	super()
	_show_where()


func _sign() -> Array:
	var town := desk.world().town
	if shown is MapPatch and shown not in town.patches:
		shown = null
	elif shown is MapSpot and shown not in desk.world().spots():
		shown = null
	elif shown is TerrainArea and shown not in town.terrain.areas:
		shown = null
	board.selected = shown
	if shown == null:
		# Such as after undoing something new that was still to be put somewhere
		board.is_placing = false
	# What a place sells is laid out to fit the size of the words
	var scale_now := StoryLook.scale_of(self)
	var place := shown as PlaceDefinition
	if shown == null:
		return [scale_now, _places_and_stalls().map(StoryWorld.title_of), _comes_and_goes()]
	if place == null:
		return [scale_now, shown]
	return [scale_now, place, place.house_price > 0] + place.stock + place.lessons


func _build() -> void:
	_side = StoryLook.panel(self, StoryLook.SIDE_PANEL)
	_scroll = StoryLook.scroll(_side)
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
	var new_place := _ask_for_new.bind("A new place", desk.shop_maker.add_place)
	StoryLook.button(top, "New place here…", new_place, StoryLook.ROW_BUTTON)
	var new_stall := _ask_for_new.bind("A new stall", desk.shop_maker.add_stall)
	StoryLook.button(top, "New stall here…", new_stall, StoryLook.ROW_BUTTON)
	StoryLook.button(top, "New picture…", _ask_for_picture, StoryLook.ROW_BUTTON)
	StoryLook.button(top, "Whole map", func() -> void: board.show_all(), StoryLook.ROW_BUTTON)
	board = StoryMapBoard.new()
	board.desk = desk
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	middle.add_child(board)
	board.picked.connect(_on_picked)
	board.moved.connect(_on_moved)
	_side.custom_minimum_size.x = SIDE_WIDTH * StoryLook.scale_of(self)


func _show_where() -> void:
	if shown == null:
		return
	var problems := desk.problems_of(shown, &"position")
	var words := problems.map(func(p: StoryProblem) -> String: return p.text)
	_where.text = "\n".join(words)
	_where.visible = not problems.is_empty()
	var is_serious := problems.any(func(p: StoryProblem) -> bool: return p.is_serious())
	_where.theme_type_variation = (StoryLook.WARNING_LABEL if is_serious else StoryLook.NOTE_LABEL)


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
	_follow_marks(marks)
	for mark in marks:
		var is_on := mark in board.finished
		var text := ("✓ " if is_on else "") + StoryMarks.words_of(mark)
		var chip := StoryLook.button(_marks, text, _toggle.bind(mark), StoryLook.DARK_CHIP_BUTTON)
		chip.toggle_mode = true
		chip.set_pressed_no_signal(is_on)
	if marks.is_empty():
		StoryLook.label(_marks, "Nothing gets done for good yet.", CandlelitStyles.SOFT_LABEL)


## Keeps the map as it's shown when a mark gets another name, and forgets marks that are gone
func _follow_marks(marks: Array[StringName]) -> void:
	if marks.size() == _known_marks.size():
		for i in marks.size():
			var at := board.finished.find(_known_marks[i])
			if at >= 0 and _known_marks[i] not in marks:
				board.finished[at] = marks[i]
	board.finished.assign(
		board.finished.filter(func(mark: StringName) -> bool: return mark in marks)
	)
	_known_marks = marks


func _rebuild() -> void:
	CandlelitStyles.clear(_form)
	if shown == null:
		_list_everything()
		return
	var top := StoryLook.box(_form, 2, true)
	StoryLook.label(top, _kind_of(shown)).size_flags_vertical = Control.SIZE_SHRINK_CENTER
	StoryLook.gap(top)
	if shown is PlaceDefinition or shown is StallSpot:
		StoryLook.button(top, "Try it in the game", wants_try.emit.bind(shown))
		StoryLook.button(top, "Copy", _copy)
		StoryLook.button(top, "Delete", _delete_spot)
	_title = CandlelitStyles.add_text(_form, "", CandlelitStyles.INK_HEADING_LABEL)
	if shown is not TerrainArea:
		var put := StoryLook.button(
			_form, "Put it somewhere by clicking", start_placing, StoryLook.CHIP_BUTTON
		)
		put.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_where = CandlelitStyles.add_text(_form, "", StoryLook.WARNING_LABEL)
	_show_where()
	if shown is QuestDefinition:
		StoryLook.button(
			_form, "Write this quest", desk.go_to.bind(shown), CandlelitStyles.INK_BUTTON
		)
	else:
		_add_fields()
	if shown is MapPatch:
		var row := HFlowContainer.new()
		_form.add_child(row)
		var town := desk.world().town
		StoryLook.button(row, "To the front", desk.document.move.bind(town, &"patches", shown, 99))
		StoryLook.button(row, "To the back", desk.document.move.bind(town, &"patches", shown, -99))
		StoryLook.button(row, "Delete", _delete_picture)
	StoryLook.button(_form, "Back to the list", open.bind(null))


func _add_fields() -> void:
	var fields := StoryFields.of(shown).filter(
		func(f: StoryField) -> bool: return f.kind != StoryField.Kind.PLACE
	)
	StoryForm.add_fields(_form, desk, shown, fields)
	if shown is PlaceDefinition:
		_add_house_button(shown)
	elif shown is StallSpot:
		_add_who_comes(shown)
	StoryForm.add_fold(_form, desk, shown)


func _add_house_button(place: PlaceDefinition) -> void:
	var is_for_sale := place.house_price > 0
	var button := StoryLook.button(
		_form,
		"Stop selling the house" if is_for_sale else "Sell a house here…",
		desk.shop_maker.set_house_for_sale.bind(place, not is_for_sale)
	)
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


## How many come to a stall, which opens them to go to one
func _add_who_comes(stall: StallSpot) -> void:
	StoryLook.label(_form, "Who comes by")
	if stall.visitors.is_empty():
		CandlelitStyles.add_text(_form, NOBODY_COMES, StoryLook.SMALL_INK_LABEL)
		return
	var count := stall.visitors.size()
	var button := StoryLook.button(
		_form,
		"%d visitor%s…" % [count, "" if count == 1 else "s"],
		_show_who_comes.bind(stall),
		StoryLook.CHIP_BUTTON
	)
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN


func _show_who_comes(stall: StallSpot) -> void:
	var picker := StoryPicker.new(desk, "Who comes by at “%s”" % StoryWorld.title_of(stall))
	for visitor in stall.visitors:
		var name := visitor.person.display_name if visitor.person != null else "Nobody"
		picker.add_option(name, visitor, visitor.person, StoryWorld.title_of(visitor))
	picker.picked.connect(func(visitor: VisitorNeed) -> void: desk.go_to(visitor))
	desk.wants_sheet.emit(picker)


## With nothing picked: every place, and what isn't always there, which is easy to miss on the map
func _list_everything() -> void:
	StoryLook.label(_form, "Places and stalls", CandlelitStyles.INK_LABEL)
	var row := HFlowContainer.new()
	_form.add_child(row)
	for spot in _places_and_stalls():
		StoryLook.button(row, StoryWorld.title_of(spot), open.bind(spot), StoryLook.CHIP_BUTTON)
	StoryLook.label(_form, "Things that come and go", CandlelitStyles.INK_LABEL)
	for line: Array in _comes_and_goes():
		var button := StoryLook.button(_form, line[1], open.bind(line[0]))
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _places_and_stalls() -> Array[MapSpot]:
	var out: Array[MapSpot] = []
	out.append_array(desk.world().town.places)
	out.append_array(desk.world().town.stalls)
	return out


## Everything that waits for a mark, as [the thing, when it's there in words]
func _comes_and_goes() -> Array[Array]:
	var out: Array[Array] = []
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
		if not waits.is_empty():
			out.append([thing, "%s: %s" % [StoryWorld.title_of(thing), " and ".join(waits)]])
	return out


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


## Asks for a name, puts it in the middle of what is shown, and waits for a click to move it
func _ask_for_new(title: String, make: Callable) -> void:
	StoryAsk.open(
		desk,
		title,
		"What is it called? Then click on the map where it goes.",
		"",
		func(name: String) -> void: desk.wants_map.emit(make.call(name, board.middle()))
	)


func _copy() -> void:
	var makers := desk.shop_maker
	var copy: MapSpot = (
		makers.copy_place(shown) if shown is PlaceDefinition else makers.copy_stall(shown)
	)
	desk.wants_map.emit(copy)


func _delete_spot() -> void:
	StoryAsk.delete(desk, shown)


func _ask_for_picture() -> void:
	StoryPatchMaker.ask_when(desk, board.middle())


func _delete_picture() -> void:
	desk.document.remove(desk.world().town, &"patches", shown, "Delete picture")
	desk.told.emit("The picture is gone. Undo brings it back.")
