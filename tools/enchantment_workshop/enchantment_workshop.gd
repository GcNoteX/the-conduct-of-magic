@tool
class_name EnchantmentWorkshop
extends Control

## The enchantment workshop: make and set up enchantments, reagents and essences, and see what
## each change does before it is saved. It runs as a scene of its own (F6) and as the
## Enchantments tab of the editor.

## These files were written or removed
signal files_saved(files: Array[String])
## Somebody else should run this scene, because nothing but tools runs here
signal play_asked(scene: String)
## The editor's Story tab should open
signal story_asked

enum Page { ENCHANTMENTS, REAGENTS, ESSENCES, TABLE, TRY }

const PAGE_NAMES: Array[String] = ["Enchantments", "Reagents", "Essences", "Table", "Try it"]
const TRIAL_SCENE := "res://tools/enchantment_workshop/workshop_trial_screen.tscn"
const NEWS_SECONDS := 4.0
## How long after the last change unsaved work is written down
const KEEP_SECONDS := 1.0
## What the workshop looks best at, in the units `WorkshopStyle.px` takes
const BEST_SIZE := Vector2(2042, 1148)
const SMALLEST_SCALE := 0.62
## It may be squeezed this much before it scrolls
const ROOM := 0.94
## A smaller change of size than this doesn't build everything again
const SCALE_STEP := 0.04

## Set by the editor before the workshop is added to it
var is_in_editor := false
## How much larger everything is on a screen with many pixels
var screen_scale := 1.0
## Where unsaved work is kept, or "" to not keep it
var drafts_file := KeptDrafts.FILE

var library: WorkshopLibrary
var runner: StudyRunner

## Everything on screen, which scrolls where even the smallest size doesn't fit
var _scroll: ScrollContainer
var _frame: Control
var _pages: Array[Control] = []
var _page_buttons: Array[Button] = []
var _holder: MarginContainer
var _undo: Button
var _redo: Button
var _save: Button
var _status: Label
var _sheet: WorkshopSheet
var _news_left := 0.0
var _keep_in := 0.0
var _page := Page.ENCHANTMENTS
## The enchanting screen is open on top
var _is_trying := false


func _ready() -> void:
	if Engine.is_editor_hint() and not is_in_editor:
		# Opened as a scene to look at, not as the workshop
		return
	library = WorkshopLibrary.new()
	var back := 0 if drafts_file.is_empty() else KeptDrafts.bring_back(library, drafts_file)
	runner = StudyRunner.new(library)
	add_child(runner)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	WorkshopStyle.scale = _fitting_scale()
	_build_ui()
	library.history.changed.connect(_on_changed)
	library.history.returned_to.connect(_go_to)
	resized.connect(_fit)
	if back > 0:
		tell("Brought back %s you hadn’t saved" % PlainWords.count(back, "change"))


func _exit_tree() -> void:
	if library != null and _keep_in > 0.0:
		_keep_drafts()


func has_changes() -> bool:
	return library != null and not library.changed_items().is_empty()


## Looks at the files again, for changes made outside the workshop
func read_files() -> void:
	library.refresh()
	runner.read_town()
	for page in _pages:
		page.refresh()


func show_page(page: Page) -> void:
	_page = page
	for i in _pages.size():
		_pages[i].visible = i == page
		_page_buttons[i].set_pressed_no_signal(i == page)
	if _pages[page] is WorkshopPage:
		_pages[page].refresh()


## Asks first if saving would take something away from the game
func ask_to_save() -> void:
	if not has_changes() or _sheet.visible or _is_trying or library.history.is_mid_step():
		return
	if runner.is_stopped:
		# What saving would change has to be known, even if the search was stopped before
		runner.want(0.0)
	runner.finish_now()
	var lines: Array[Dictionary] = []
	var blocked: Array[WorkshopItem] = []
	var good: Array[WorkshopItem] = []
	for item in library.changed_items():
		if ContentProblems.can_be_saved(item, library):
			good.append(item)
			if item.deleted:
				lines.append(
					{text = "%s goes away for good." % item.title(), colour = WorkshopStyle.BAD}
				)
			continue
		blocked.append(item)
		for problem in ContentProblems.of(item, library, null):
			if problem.level == WorkshopProblem.Level.STOP:
				lines.append(
					{text = "%s: %s" % [item.title(), problem.text], colour = WorkshopStyle.BAD}
				)
	if runner.impact != null and not good.is_empty():
		for line in runner.impact.lines:
			lines.append({text = line.text, colour = ImpactList.COLOURS[line.turn]})
	if not blocked.is_empty():
		_ask_about_blocked(blocked, good, lines)
		return
	if lines.is_empty():
		_save_items(good)
		return
	(
		_sheet
		. ask(
			"Saving changes what can be made",
			lines,
			[
				{
					text = "Save",
					action = _save_items.bind(good),
					style = CandlelitStyles.GOLD_BUTTON
				},
				{text = "Keep working", action = Callable()},
			]
		)
	)


func _ask_about_blocked(
	blocked: Array[WorkshopItem], good: Array[WorkshopItem], lines: Array[Dictionary]
) -> void:
	var answers: Array[Dictionary] = [
		{
			text = "Show me",
			action = _go_to.bind(blocked[0]),
			style = CandlelitStyles.GOLD_BUTTON,
		}
	]
	if not good.is_empty():
		answers.append({text = "Save the rest", action = _save_items.bind(good)})
	answers.append({text = "Keep working", action = Callable()})
	_sheet.ask("Something isn’t finished", lines, answers)


func _save_items(items: Array[WorkshopItem]) -> void:
	var saver := ContentSaver.new()
	var problem := saver.save(library, items)
	files_saved.emit(saver.written)
	_keep_drafts()
	runner.read_town()
	_refresh_bar()
	for page in _pages:
		page.refresh()
	if problem.is_empty():
		tell("Saved %s." % PlainWords.count(items.size(), "change"))
	else:
		_sheet.ask(
			"Not everything was saved",
			[{text = problem, colour = WorkshopStyle.BAD}],
			[{text = "All right", action = Callable()}]
		)


## Shows a line of news for a moment
func tell(text: String) -> void:
	_status.text = text
	_status.add_theme_color_override("font_color", WorkshopStyle.GOOD)
	_news_left = NEWS_SECONDS


func _process(delta: float) -> void:
	if _keep_in > 0.0:
		_keep_in -= delta
		if _keep_in <= 0.0:
			_keep_drafts()
	if _news_left > 0.0:
		_news_left -= delta
		if _news_left <= 0.0:
			_refresh_bar()


## Boxes to type in have an undo of their own, which knows nothing of the other changes
func _input(event: InputEvent) -> void:
	var typing_in := get_viewport().gui_get_focus_owner()
	if (typing_in is LineEdit or typing_in is TextEdit) and is_ancestor_of(typing_in):
		_shortcut_input(event)


func _shortcut_input(event: InputEvent) -> void:
	if library == null or not is_visible_in_tree() or not event is InputEventKey:
		return
	var key := event as InputEventKey
	if not key.pressed or not key.is_command_or_control_pressed() or key.alt_pressed:
		return
	match key.keycode:
		KEY_Z when key.shift_pressed:
			_step(false)
		KEY_Z:
			_step(true)
		KEY_Y:
			_step(false)
		KEY_S:
			ask_to_save()
		_:
			return
	get_viewport().set_input_as_handled()


func _step(back: bool) -> void:
	if _sheet.visible or _is_trying or library.history.is_mid_step():
		return
	var words := library.history.undo_words() if back else library.history.redo_words()
	if words.is_empty():
		tell("Nothing left to undo" if back else "Nothing left to redo")
		return
	if back:
		library.history.undo()
	else:
		library.history.redo()
	tell("%s %s" % ["Undid" if back else "Did again:", words])


func _keep_drafts() -> void:
	_keep_in = 0.0
	if not drafts_file.is_empty():
		KeptDrafts.keep(library, drafts_file)


## Everything as large as fits, between readable and as large as the game
func _fitting_scale() -> float:
	var fits := minf(size.x / BEST_SIZE.x, size.y / BEST_SIZE.y)
	return clampf(fits, SMALLEST_SCALE * screen_scale, WorkshopStyle.FULL_SCALE * screen_scale)


func _fit() -> void:
	var fitting := _fitting_scale()
	if is_visible_in_tree() and absf(fitting - WorkshopStyle.scale) > SCALE_STEP:
		WorkshopStyle.scale = fitting
		_build_ui.call_deferred()


## Builds everything on screen, again if the size changed. The drafts stay as they are.
func _build_ui() -> void:
	library.history.commit()
	var items: Array[WorkshopItem] = []
	for page in _pages:
		items.append(page.item if page is WorkshopPage else null)
	if _scroll != null:
		_scroll.queue_free()
		remove_child(_scroll)
	theme = WorkshopStyle.make_theme()
	_scroll = ScrollContainer.new()
	_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_scroll)
	# Under the trial, if one is open
	move_child(_scroll, 0)
	_frame = Control.new()
	_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_frame.custom_minimum_size = (BEST_SIZE * SMALLEST_SCALE * ROOM * screen_scale).floor()
	_scroll.add_child(_frame)
	var backdrop := ColorRect.new()
	backdrop.color = WorkshopStyle.BACKDROP
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame.add_child(backdrop)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, int(WorkshopStyle.px(20)))
	_frame.add_child(margin)
	var column := WorkshopStyle.add_column(margin, 14)
	_build_bar(column)
	_holder = MarginContainer.new()
	_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_holder)
	_build_pages()
	_sheet = WorkshopSheet.new()
	_frame.add_child(_sheet)
	for i in items.size():
		if items[i] != null and not items[i].deleted:
			_pages[i].open(items[i])
	show_page(_page)
	_refresh_bar()


func _build_bar(column: VBoxContainer) -> void:
	var bar := WorkshopStyle.add_row(column, 8)
	var title := CandlelitStyles.add_label(bar, "Enchantment workshop", CandlelitStyles.TITLE_LABEL)
	title.custom_minimum_size.x = WorkshopStyle.px(390)
	_page_buttons = WorkshopStyle.add_choices(bar, PAGE_NAMES, 0, show_page)
	_page_buttons[Page.ESSENCES].tooltip_text = PlainWords.ABOUT_ESSENCE
	_status = CandlelitStyles.add_label(bar, "")
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_undo = CandlelitStyles.add_button(bar, "Undo", _step.bind(true))
	_redo = CandlelitStyles.add_button(bar, "Redo", _step.bind(false))
	_save = CandlelitStyles.add_button(bar, "Save", ask_to_save, CandlelitStyles.GOLD_BUTTON)
	_save.custom_minimum_size.x = WorkshopStyle.px(110)


func _build_pages() -> void:
	var enchantments := EnchantmentPage.new(library, runner, WorkshopItem.Kind.ENCHANTMENT)
	var reagents := ReagentPage.new(library, runner, WorkshopItem.Kind.REAGENT)
	var essences := EssencePage.new(library, runner, WorkshopItem.Kind.ESSENCE)
	TownReport.has_story_tab = is_in_editor
	enchantments.story_asked.connect(story_asked.emit)
	for page: WorkshopPage in [enchantments, reagents, essences]:
		page.delete_asked.connect(_ask_to_delete)
	var table := TablePage.new(library, runner)
	table.enchantment_asked.connect(_show_enchantment)
	var trying := TryPage.new(library)
	trying.trial_asked.connect(_try)
	_pages = [enchantments, reagents, essences, table, trying]
	for page in _pages:
		page.hide()
		_holder.add_child(page)


func _on_changed(_item: WorkshopItem) -> void:
	runner.want()
	_news_left = 0.0
	_keep_in = KEEP_SECONDS
	_refresh_bar()


func _go_to(item: WorkshopItem) -> void:
	var page: Page = item.kind as Page
	show_page(page)
	if not item.deleted and (_pages[page] as WorkshopPage).item != item:
		_pages[page].open(item)


func _refresh_bar() -> void:
	var history := library.history
	_undo.disabled = not history.can_undo()
	_undo.tooltip_text = "Undo %s" % history.undo_words() if history.can_undo() else ""
	_redo.disabled = not history.can_redo()
	_redo.tooltip_text = "Redo %s" % history.redo_words() if history.can_redo() else ""
	var changes := library.changed_items().size()
	_save.disabled = changes == 0
	_status.text = "Everything is saved"
	if changes > 0:
		_status.text = "%s not saved" % PlainWords.count(changes, "change")
	_status.add_theme_color_override(
		"font_color", CandlelitStyles.GOLD if changes > 0 else WorkshopStyle.QUIET
	)


func _ask_to_delete(item: WorkshopItem) -> void:
	if item.is_new():
		library.delete(item)
		return
	var lines: Array[Dictionary] = []
	for user in _users_of(item):
		lines.append({text = user})
	if lines.is_empty():
		(
			_sheet
			. ask(
				"Delete %s?" % item.title(),
				[
					{
						text =
						"Nothing else uses it. Its file goes when you save, and Undo brings it back."
					}
				],
				[
					{
						text = "Delete",
						action = library.delete.bind(item),
						style = CandlelitStyles.LEAVE_BUTTON,
					},
					{text = "Keep it", action = Callable()},
				]
			)
		)
		return
	lines.push_front(
		{
			text = "The game would break without it. Take it out of these first:",
			colour = WorkshopStyle.BAD
		}
	)
	_sheet.ask("%s is still used" % item.title(), lines, [{text = "Keep it", action = Callable()}])


## Who uses something, each as a line of text
func _users_of(item: WorkshopItem) -> PackedStringArray:
	var out: PackedStringArray = []
	var shape := item.saved as EnchantmentShape
	if shape != null:
		for lesson in TownUses.lessons(library.town, shape):
			out.append("Learned: %s" % lesson)
		var people: PackedStringArray = []
		for wish in runner.wishes:
			if wish.wants(shape.id) and wish.who not in people:
				people.append(wish.who)
		if not people.is_empty():
			out.append("Asked for by %s" % PlainWords.list(people))
	for file in TownUses.files_needing(item.path, library.town):
		out.append("Its file is named in %s" % file.trim_prefix("res://"))
	return out


func _show_enchantment(shape: EnchantmentShape, order: StudiedOrder) -> void:
	var item := library.find_id(WorkshopItem.Kind.ENCHANTMENT, shape.id)
	if item == null:
		return
	_go_to(item)
	if order != null:
		(_pages[Page.ENCHANTMENTS] as EnchantmentPage).show_order(order)


## Inside the editor only tools run, so there the trial goes to a file and the game opens it
func _try(trial: WorkshopTrial) -> void:
	if is_in_editor:
		var error := ResourceSaver.save(trial, WorkshopTrial.FILE)
		if error == OK:
			play_asked.emit(TRIAL_SCENE)
		else:
			tell("The trial couldn’t be written down: %s." % error_string(error))
		return
	var screen: WorkshopTrialScreen = (load(TRIAL_SCENE) as PackedScene).instantiate()
	screen.trial = trial
	screen.closed.connect(
		func() -> void:
			_is_trying = false
			screen.queue_free()
	)
	_is_trying = true
	add_child(screen)
