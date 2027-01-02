@tool
class_name StoryWriter
extends Control

## The story tool: write quests, visitors and people, place things on the map, and see what leads
## to what. It's an ordinary scene, shown as the “Story” tab by addons/story_writer and run on its
## own with F6.

## The writer wants to play something in the real town. Left to the editor when it's there.
signal wants_game(scene: String)
## Files were written or deleted
signal saved(paths: Array[String])

enum Tab { QUESTS, VISITORS, PEOPLE, GOODS, MAP, OVERVIEW }

const TAB_NAMES: Dictionary[Tab, String] = {
	Tab.QUESTS: "Quests",
	Tab.VISITORS: "Visitors",
	Tab.PEOPLE: "People",
	Tab.GOODS: "Goods",
	Tab.MAP: "Map",
	Tab.OVERVIEW: "What leads to what",
}
const TRY_SCENE := "res://tools/story_writer/try_it.tscn"
## How long after the last change the story is read through for problems
const CHECK_SECONDS := 0.5
const SCALES: Array[float] = [0.85, 1.0, 1.15, 1.3]
const SHEET_EDGE := 26.0
const CHANGED_OUTSIDE := (
	"Something else wrote them, such as git or the inspector, and you have changes here that"
	+ " aren’t saved."
)

## Where the story is read from and saved to
@export var folder: String = StoryFiles.TOWN_FOLDER
## How much larger everything is, on top of what the writer picked
@export var base_scale: float = 1.0
## Whether somebody listens to `wants_game`, such as the editor
var is_in_editor := false

var desk: StoryDesk

var _pages: Dictionary[Tab, StoryPage] = {}
var _tabs: Dictionary[Tab, Button] = {}
var _tab := Tab.QUESTS
var _undo: Button
var _redo: Button
var _save: Button
var _problems_button: Button
var _problems: StoryProblemList
var _body: HBoxContainer
var _told: StoryTold
var _checking: Timer
var _shade: ColorRect
var _sheet_holder: PanelContainer
var _sheet: Control
var _scale_step := 1
var _is_outside_asked := false
var _is_keeping := false


func _ready() -> void:
	# In the editor this only runs inside the Story tab, never for the scene being edited
	if Engine.is_editor_hint() and not is_in_editor:
		return
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_IN and desk != null and is_visible_in_tree():
		look_outside()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST and desk != null and _has_own_window():
		_on_close_wanted()
	elif what == NOTIFICATION_EXIT_TREE and desk != null and _is_keeping:
		_keep()


## Undo, redo and save from anywhere in the tool, unless another part of the editor is typed in
func _input(event: InputEvent) -> void:
	if desk == null or not is_visible_in_tree():
		return
	var key := event as InputEventKey
	if key == null or not key.pressed:
		return
	var focused := get_viewport().gui_get_focus_owner()
	if focused != null and not is_ancestor_of(focused):
		return
	if key.keycode == KEY_ESCAPE and _sheet != null:
		_show_sheet(null)
	elif key.keycode == KEY_S and key.is_command_or_control_pressed():
		save()
	elif not (_sheet == null and StoryTyping.undo_or_redo(event, desk.document)):
		return
	get_viewport().set_input_as_handled()


## Opens something where it can be changed
func go_to(home: Resource, thing: Resource = null, property: StringName = &"") -> void:
	var tab := Tab.MAP
	if home is QuestDefinition and property != &"position":
		tab = Tab.QUESTS
	elif home is VisitorNeed:
		tab = Tab.VISITORS
	elif home is PersonDefinition:
		tab = Tab.PEOPLE
	elif home is GoodsDefinition:
		tab = Tab.GOODS
	show_tab(tab)
	_pages[tab].open(home, thing, property)


func show_tab(tab: Tab) -> void:
	_tab = tab
	for other in _pages:
		_pages[other].visible = other == tab
		_tabs[other].set_pressed_no_signal(other == tab)
	_pages[tab].sync()
	# It may have been read through while another tab was open
	_pages[tab].sync_problems()
	if tab == Tab.OVERVIEW:
		(_pages[tab] as StoryOverviewPage).show_all.call_deferred(true)


## Writes every changed file. Returns whether that worked.
func save() -> bool:
	if not desk.document.is_dirty():
		_tell("Nothing to save.")
		return true
	if desk.document.is_changed_outside():
		_ask_about_outside()
		return false
	return _save_now()


func is_dirty() -> bool:
	return desk != null and desk.document.is_dirty()


## Notices files that something else wrote, such as git, and reads them if nothing would be lost
func look_outside() -> void:
	if _is_outside_asked or _sheet != null or not desk.document.is_changed_outside():
		return
	if desk.document.is_dirty():
		_ask_about_outside()
	else:
		_load_again()
		_tell("The files changed outside the tool, so they were read again.")


func play(thing: Resource) -> void:
	if thing is QuestDefinition:
		_show_sheet(StoryPlaySheet.new(desk, thing))
	elif thing is VisitorNeed:
		_show_sheet(StoryStallSheet.new(desk, thing))


## Saves, and starts the town next to somebody
func try_in_game(thing: Resource) -> void:
	if _told.is_waiting():
		return
	var problems := desk.problems_in(thing).filter(
		func(p: StoryProblem) -> bool: return p.kind == StoryProblem.Kind.BREAKS
	)
	if not problems.is_empty():
		_tell("Not yet: %s" % problems[0].text)
		return
	if desk.document.is_dirty() and not save():
		return
	if not StoryTrial.write_plan(thing):
		_tell("The game can’t be started: nothing can be written to the user folder.")
		return
	if is_in_editor:
		wants_game.emit(TRY_SCENE)
	else:
		OS.create_instance(["--path", ProjectSettings.globalize_path("res://"), TRY_SCENE])
	_told.wait_for_town()


## When it's run on its own. Inside the editor or a test, the window isn't its to change.
func _has_own_window() -> bool:
	return not is_in_editor and get_tree().current_scene == self


func _save_now() -> bool:
	var count := _count_changed()
	var is_saved := desk.document.save()
	# Now, as the editor may be about to close
	_keep()
	if is_saved:
		_tell("Saved %d file%s." % [count, "" if count == 1 else "s"])
	else:
		_tell("Not everything was saved. %s" % " ".join(desk.document.files.errors))
	return is_saved


func _open_first_changed() -> void:
	for thing in desk.document.dirty_files():
		if thing is not TownDefinition and thing is not MapTerrain:
			go_to(thing)
			return
	show_tab(Tab.MAP)


func _count_changed() -> int:
	return desk.document.dirty_files().size() + desk.document.deleted_paths().size()


func _ask_about_outside() -> void:
	_is_outside_asked = true
	(
		StoryAsk
		. choose(
			desk,
			"The story files changed outside the tool",
			CHANGED_OUTSIDE,
			{
				"Read them, and lose what I did": _load_again,
				"Keep mine, and save over them": _keep_mine,
			}
		)
	)


func _keep_mine() -> void:
	desk.document.keep_mine()
	_save_now()


func _load_again() -> void:
	_is_outside_asked = false
	var open := _pages[_tab].shown
	if not desk.document.load_all():
		_tell(" ".join(desk.document.files.errors))
		return
	for page: StoryPage in _pages.values():
		page.shown = null
	desk.check()
	for thing in desk.world().files():
		if open != null and thing.resource_path == open.resource_path:
			_pages[_tab].open(thing)
			return
	_pages[_tab].sync()


func _on_close_wanted() -> void:
	if not is_dirty():
		get_tree().quit()
		return
	(
		StoryAsk
		. choose(
			desk,
			"Close without saving?",
			"There are changes that aren’t saved yet.",
			{
				"Keep writing": desk.close_sheet,
				"Throw them away": _throw_away_and_close,
				"Save and close": _save_and_close,
			}
		)
	)


func _throw_away_and_close() -> void:
	StoryUnsaved.forget(folder)
	get_tree().quit()


func _save_and_close() -> void:
	if save():
		get_tree().quit()


func _on_changed() -> void:
	_pages[_tab].sync()
	_checking.start(CHECK_SECONDS)
	_refresh_top()
	if not _is_keeping:
		_is_keeping = true
		_keep.call_deferred()


## At once and not now and then, so that not a letter is lost if everything stops
func _keep() -> void:
	_is_keeping = false
	StoryUnsaved.keep(desk.document)


## Says what was undone, as it may be far from what the writer is looking at
func _on_went_back(edit: StoryEdit, is_redo: bool) -> void:
	var thing := edit.thing()
	var home: Object = desk.world().quest_of(thing)
	if home == null:
		home = desk.world().place_of(thing)
	var where := StoryWorld.name_of(home if home != null else thing)
	var text := ("Did “%s” again" if is_redo else "Undid “%s”") % edit.name
	_tell(text + (" in %s." % where if not where.is_empty() else "."))
	# It may have put back what was wrong, or right, all at once
	desk.check()


func _on_checked() -> void:
	_pages[_tab].sync_problems()
	_problems.refresh()
	_refresh_top()


func _refresh_top() -> void:
	var document := desk.document
	_undo.disabled = not document.can_undo()
	_undo.tooltip_text = "Undo: %s (Ctrl+Z)" % document.undo_name() if document.can_undo() else ""
	_redo.disabled = not document.can_redo()
	_redo.tooltip_text = "Redo: %s (Ctrl+Y)" % document.redo_name() if document.can_redo() else ""
	var is_changed := document.is_dirty()
	_save.disabled = not is_changed
	_save.text = "● Save" if is_changed else "Saved"
	_save.tooltip_text = "%d changed (Ctrl+S)" % _count_changed() if is_changed else ""
	var serious := desk.problems.filter(func(p: StoryProblem) -> bool: return p.is_serious())
	var open := desk.problems.filter(
		func(p: StoryProblem) -> bool: return p.kind != StoryProblem.Kind.NOTE
	)
	if not serious.is_empty():
		_problems_button.text = "%d to fix" % serious.size()
	elif not open.is_empty():
		_problems_button.text = "%d to look at" % open.size()
	else:
		_problems_button.text = "All good"
	_problems_button.theme_type_variation = (
		CandlelitStyles.LEAVE_BUTTON if not serious.is_empty() else StoryLook.TAB_BUTTON
	)


func _tell(text: String) -> void:
	_told.tell(text)


## Lays something over everything, or takes it away if `sheet` is null
func _show_sheet(sheet: Control) -> void:
	if _sheet != null:
		_sheet.queue_free()
	_sheet = sheet
	_shade.visible = sheet != null
	if sheet == null:
		_is_outside_asked = false
		return
	CandlelitStyles.clear(_sheet_holder)
	var is_large := sheet is StoryPlaySheet or sheet is StoryStallSheet
	_sheet_holder.size_flags_horizontal = (
		Control.SIZE_EXPAND_FILL if is_large else Control.SIZE_SHRINK_CENTER | Control.SIZE_EXPAND
	)
	_sheet_holder.size_flags_vertical = (
		Control.SIZE_EXPAND_FILL if is_large else Control.SIZE_SHRINK_CENTER | Control.SIZE_EXPAND
	)
	_sheet_holder.add_child(sheet)


func _show_on_map(thing: Resource) -> void:
	show_tab(Tab.MAP)
	var page := _pages[Tab.MAP] as StoryMapPage
	page.open(thing)
	if thing is MapSpot:
		page.start_placing()


func _change_scale(by: int) -> void:
	_scale_step = clampi(_scale_step + by, 0, SCALES.size() - 1)
	theme = StoryLook.make_theme(SCALES[_scale_step] * base_scale)


func _build() -> void:
	var document := StoryDocument.new(StoryFiles.new(folder))
	theme = StoryLook.make_theme(SCALES[_scale_step] * base_scale)
	var backdrop := ColorRect.new()
	backdrop.color = CandlelitStyles.DUSK
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	if not document.load_all():
		var words := CandlelitStyles.add_text(self, "\n".join(document.files.errors))
		words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, 0, 40)
		return
	desk = StoryDesk.new(document)
	var all := StoryLook.box(self, 0)
	all.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_top(all)
	_body = StoryLook.box(all, 0, true) as HBoxContainer
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_build_pages()
	_problems = StoryProblemList.new()
	_body.add_child(_problems)
	_problems.set_up(desk)
	_problems.hide()
	_problems.wants_to_close.connect(_problems.hide)
	_build_sheet_holder()
	_told = StoryTold.new()
	add_child(_told)
	_checking = Timer.new()
	_checking.one_shot = true
	_checking.timeout.connect(desk.check)
	add_child(_checking)
	document.changed.connect(_on_changed)
	document.went_back.connect(_on_went_back)
	document.saved.connect(saved.emit)
	desk.problems_changed.connect(_on_checked)
	desk.wants_to_go.connect(go_to)
	desk.wants_map.connect(_show_on_map)
	desk.wants_sheet.connect(_show_sheet)
	desk.told.connect(_tell)
	if _has_own_window():
		get_tree().auto_accept_quit = false
		# As in the editor, a smaller window shows less instead of smaller words
		get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var brought_back := StoryUnsaved.bring_back(document)
	show_tab(Tab.QUESTS)
	desk.check()
	if not brought_back.is_empty():
		_tell(brought_back)
		_open_first_changed()


func _build_top(parent: Node) -> void:
	var bar := StoryLook.box(StoryLook.panel(parent, StoryLook.SIDE_PANEL), 6, true)
	for tab in TAB_NAMES:
		var button := StoryLook.button(
			bar, TAB_NAMES[tab], show_tab.bind(tab), StoryLook.TAB_BUTTON
		)
		button.toggle_mode = true
		_tabs[tab] = button
	StoryLook.gap(bar)
	var smaller := StoryLook.button(bar, "A−", _change_scale.bind(-1), StoryLook.TAB_BUTTON)
	smaller.tooltip_text = "Smaller words"
	var larger := StoryLook.button(bar, "A+", _change_scale.bind(1), StoryLook.TAB_BUTTON)
	larger.tooltip_text = "Larger words"
	_undo = StoryLook.button(bar, "Undo", func() -> void: desk.document.undo(), &"Button")
	_redo = StoryLook.button(bar, "Redo", func() -> void: desk.document.redo(), &"Button")
	_problems_button = StoryLook.button(
		bar,
		"",
		func() -> void:
			_problems.visible = not _problems.visible
			_problems.refresh(),
		StoryLook.TAB_BUTTON
	)
	_save = StoryLook.button(bar, "Save", func() -> void: save(), CandlelitStyles.GOLD_BUTTON)
	_save.custom_minimum_size.x = 96.0


func _build_pages() -> void:
	var quests := StoryQuestPage.new()
	quests.wants_play.connect(play)
	quests.wants_try.connect(try_in_game)
	var visitors := StoryVisitorPage.new()
	visitors.wants_play.connect(play)
	visitors.wants_try.connect(try_in_game)
	var map := StoryMapPage.new()
	map.wants_try.connect(try_in_game)
	_pages = {
		Tab.QUESTS: quests,
		Tab.VISITORS: visitors,
		Tab.PEOPLE: StoryPeoplePage.new(),
		Tab.GOODS: StoryGoodsPage.new(),
		Tab.MAP: map,
		Tab.OVERVIEW: StoryOverviewPage.new(),
	}
	for page: StoryPage in _pages.values():
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_body.add_child(page)
		page.set_up(desk)


func _build_sheet_holder() -> void:
	_shade = ColorRect.new()
	_shade.color = Color(CandlelitStyles.NIGHT, 0.72)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.hide()
	add_child(_shade)
	var edge := MarginContainer.new()
	edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, 0, int(SHEET_EDGE))
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.add_child(edge)
	_sheet_holder = StoryLook.panel(edge, StoryLook.PAGE_PANEL)
