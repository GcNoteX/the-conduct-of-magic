class_name TownScreen
extends Control

## The town prototype: walk the map, follow quests, sell at a stall, and buy the house. It passes
## time, opens the right panel for what the player does, and says when it's a good moment to save
## (see TownKeeper). The rules are in TownSession.

const MAIN_MENU_SCENE := "res://menus/main_menu.tscn"
## Game minutes that pass each second
const WALKING_SPEED := 2.5
const ENCHANTING_SPEED := 0.5
## Between a panel and what is in the corner of the map
const CORNER_GAP := 16.0
const SWITCHES_MARGIN := 20
## While enchanting, news goes on the binding, which is in this part of the screen in all layouts
const BESIDE_BOARD := 0.5
const UNDER_BOARD := 0.17
const SIDEBAR_WIDTH := SidebarView.DRAWER_WIDTH
const INTRO := (
	"You have a bag, a little gold and two enchantments. Buy plain things in the market, enchant"
	+ " them from your bag, and sell them at a stall in the market or the plaza. With 1,000 gold"
	+ " the house in town is yours.\n\nOut on the map, a “!” is somebody with something going on."
	+ " There’s no rush, and every one of them leaves something changed.\n\nClick the map to walk"
	+ " there, and press M to see all of it."
)
const ALREADY_ENCHANTED := "It already has %s. You can add to it or change it"

@export var town: TownDefinition
## The table and awning of the player's stall
@export var stall_table: Texture2D

var session: TownSession
## Off in tests, so they don't touch the player's save
var saves_progress := true
## Where the player's runs are, or null for the usual folder
var slots: TownSlots

var _keeper: TownKeeper
var _pause: TownPause
var _map: TownMap
var _cursor: TownCursor
var _hud: TownHud
var _comfort: TownComfort
var _curtain: Curtain
## The drawer and the corner box of the layout the HUD starts with
var _sidebar: TownSidebar:
	get:
		return _hud.sidebar_view().sidebar
var _status: TownStatus:
	get:
		return _hud.sidebar_view().status
## The middle of the map that panels have to themselves
var _centre: CenterContainer
var _grid_button: Button
var _whole_button: Button
var _song_button: Button
var _switches: HBoxContainer
var _news: TownNews
## How far the sidebar is out, from 0 to 1
var _sidebar_out: float:
	get:
		return _hud.sidebar_view().out
	set(value):
		_hud.sidebar_view().out = value
var _shade: ColorRect
var _place_panel: PlacePanel
var _quest_panel: QuestPanel
var _rest_panel: RestPanel
var _notice: TownNotice
var _enchanting: EnchantingScreen
var _stall: StallScreen
var _open_panel: Control
var _enchanted_item: CarriedGoods
var _refresh_queued := false
## Whether the player has been told that the house is theirs
var _has_won := false

@onready var _music: MusicPlaylist = $Music
@onready var _sounds: TownSounds = $Sounds


func _ready() -> void:
	theme = CandlelitStyles.THEME
	Settings.register_theme(theme)
	_build_ui()
	_build_saving()
	var saved := _keeper.take_run(town) if saves_progress else null
	start(saved)
	if saves_progress:
		_comfort.remember()
		_grid_button.set_pressed_no_signal(_map.shows_grid)
	if saved != null and _keeper.was_picked and _keeper.notes.is_empty():
		_close_panel()
		return
	var choices: Dictionary[String, Callable] = {"Begin": _close_panel}
	var words := INTRO
	if saved != null:
		words = "You left off on %s." % saved.summary().to_lower()
		choices = {"Carry on": _close_panel, "Start a new run": _start_again}
	_open(_notice)
	_notice.open("Hollowmere", "\n\n".join(_keeper.notes + PackedStringArray([words])), choices)


func start(run: TownRun) -> void:
	session = TownSession.new(town, run)
	_has_won = session.has_house()
	session.changed.connect(_queue_refresh)
	session.announced.connect(_on_announced)
	session.morning_came.connect(_on_morning)
	session.travel.walk_ended.connect(_queue_refresh)
	session.travel.ran_out_of_energy.connect(_on_rest_wanted)
	_cursor.session = session
	_map.show_session(session)
	_hud.show_session(session)
	_comfort.show_session(session)
	_keeper.follow(session)
	_sounds.show_session(session)


## Goes straight to the map with a run made for trying something, without the opening words
func start_with(run: TownRun) -> void:
	start(run)
	_close_panel()


func _process(delta: float) -> void:
	if _enchanting.visible:
		session.advance(delta * ENCHANTING_SPEED)
		_enchanting.show_time(TownClock.clock_text(session.run.minutes))
	elif _open_panel == null and session.travel.is_walking():
		session.travel.walk(delta * WALKING_SPEED * _comfort.speed())


func _start_again() -> void:
	if _keeper.begin_new() != OK:
		_tell(TownKeeper.FAILED)
		return
	start(null)
	_close_panel()


func _queue_refresh() -> void:
	# The clock changes every frame; the lists only need it when something else did
	if session.travel.is_walking() or _enchanting.visible or _rest_panel.is_asleep():
		var tick := RestPanel.TICK if _rest_panel.is_asleep() else TownClock.TICK
		_hud.pass_time(tick)
	elif not _refresh_queued:
		_refresh_queued = true
		_refresh.call_deferred()


func _refresh() -> void:
	_refresh_queued = false
	_refresh_sidebar()
	if _open_panel == _place_panel:
		_place_panel.refresh()
		if session.has_house() and not _has_won:
			_has_won = true
			_show_win()
	elif _open_panel == _quest_panel:
		_quest_panel.refresh()


func _refresh_sidebar() -> void:
	_hud.refresh()


func _on_announced(text: String) -> void:
	_tell(text)
	_refresh_sidebar.call_deferred()


func _save() -> void:
	_keeper.ask_to_save()


# The sidebar


func is_sidebar_open() -> bool:
	return _sidebar_out > 0.5 or _hud.part() != HudView.Part.NONE


func open_sidebar(is_open: bool) -> void:
	if is_open != (_hud.part() != HudView.Part.NONE):
		_hud.toggle()


func _on_toggle_wanted() -> void:
	_hud.toggle()


func _on_grid_toggled() -> void:
	_map.shows_grid = not _map.shows_grid
	_grid_button.set_pressed_no_signal(_map.shows_grid)


func _show_whole(is_whole: bool) -> void:
	if _map.shows_whole != is_whole:
		_map.shows_whole = is_whole
	_whole_button.set_pressed_no_signal(is_whole)


func _on_zoom_wanted(steps: int, at: Vector2) -> void:
	_map.zoom_by(steps, at)
	_whole_button.set_pressed_no_signal(_map.shows_whole)


## The map takes whatever the HUD leaves, and panels the part of it that isn't covered
func _lay_out() -> void:
	var map_room := _hud.view().map_margins()
	_map.offset_left = map_room.x
	_map.offset_top = map_room.y
	_map.offset_right = -map_room.z
	_map.offset_bottom = -map_room.w
	var panel_room := _hud.view().panel_margins() - map_room
	for panel: TownPanel in [_place_panel, _quest_panel]:
		panel.room = _map.size.x - panel_room.x - panel_room.z
	panel_room = _clear_of_corner(panel_room)
	_centre.offset_left = panel_room.x
	_centre.offset_top = panel_room.y
	_centre.offset_right = -panel_room.z
	_centre.offset_bottom = -panel_room.w
	_map.side_covers = _hud.view().whole_map_covers()
	_map.bottom_cover = _switches.size.y + SWITCHES_MARGIN
	_lay_out_news()


## Moves the open panel aside by as much as the time in the corner would cover of it, or down if
## there is no room at the side
func _clear_of_corner(around: Vector4) -> Vector4:
	var corner := _hud.view().corner_size()
	if _open_panel == null or corner == Vector2.ZERO:
		return around
	corner += Vector2.ONE * CORNER_GAP
	var panel := _open_panel.get_combined_minimum_size()
	var free := _map.size - Vector2(around.x + around.z, around.y + around.w)
	var spare := (free - panel).max(Vector2.ZERO)
	var too_high := corner.y - spare.y / 2.0
	var too_wide := corner.x - spare.x / 2.0
	if too_high <= 0.0 or too_wide <= 0.0:
		return around
	if too_wide * 2.0 <= spare.x:
		around.z += too_wide * 2.0
	else:
		around.y += minf(too_high * 2.0, spare.y)
	return around


## News stays clear of the small buttons, the goods at the stall, the list and the panels
func _lay_out_news() -> void:
	if _enchanting.visible:
		_news.lay_out(Vector4(0.0, 0.0, size.x * BESIDE_BOARD, size.y * UNDER_BOARD), false)
		return
	if _stall.visible:
		_news.lay_out(_stall.view().news_margins(), false)
		return
	var used := _hud.view().panel_margins()
	used.w += maxf(_map.bottom_cover, _hud.view().bottom_height())
	if _comfort.list.visible:
		used.z += _comfort.list.size.x
	_news.lay_out(used, _open_panel != null)


func _tell(text: String) -> void:
	_news.tell(text)
	_lay_out.call_deferred()


# Walking


## Clicking somebody in range talks to them, and clicking anybody else walks there. Arriving
## opens nothing by itself.
func _on_picked_thing(thing: MapSpot) -> void:
	if session.is_at(thing.position):
		session.travel.stop_walking()
		_use(thing)
	else:
		_walk(session.route_to(thing))


func _use(thing: MapSpot) -> void:
	if thing is PlaceDefinition:
		_open(_place_panel)
		_place_panel.open(session, thing)
	elif thing is QuestDefinition:
		_open(_quest_panel)
		_quest_panel.open(session, thing)
	elif thing is StallSpot:
		_cursor.enabled = false
		_stall.show()
		_stall.open(session, thing)
		_comfort.give_keys_to(_stall)
		_lay_out()
		_curtain.lift()


func _on_picked_ground(point: Vector2) -> void:
	_walk(session.route_to_ground(point))


## Starts walking, or says why not if `route` is null
func _walk(route: TownRoute) -> void:
	_show_whole(false)
	_comfort.give_keys_to(null)
	if route == null:
		_tell("There’s no way to walk there.")
	elif session.run.energy < 1.0:
		_on_rest_wanted()
	else:
		session.travel.start_walking(route)
		_comfort.mention_hurrying(route)
		_map.follow_player()


## Uses whatever the player is standing at, for the key that does it
func _use_nearest() -> void:
	var spots: Array[MapSpot] = []
	spots.append_array(session.quest_people())
	spots.append_array(session.places())
	spots.append_array(town.stalls)
	var nearest: MapSpot = null
	for spot in spots:
		var gap := spot.position.distance_to(session.run.position)
		if session.is_at(spot.position):
			if nearest == null or gap < nearest.position.distance_to(session.run.position):
				nearest = spot
	if nearest != null:
		_on_picked_thing(nearest)


func _on_stopped() -> void:
	session.travel.stop_walking()


func _on_morning() -> void:
	_tell("It’s the morning of day %d. There are fresh goods." % session.day())
	_save()


# Panels


func _open(panel: Control) -> void:
	_close_panel()
	_open_panel = panel
	_lay_out()
	PanelEaser.ease_in(_shade, Vector2.ZERO)
	PanelEaser.ease_in(panel)
	_cursor.enabled = false
	_comfort.close_list()
	_comfort.give_keys_to(panel)


## A panel that gets wider or taller may have to make room for the corner
func _on_panel_resized(panel: Control) -> void:
	if panel == _open_panel:
		_lay_out()


func _close_panel() -> void:
	if _open_panel != null:
		PanelEaser.ease_out(_open_panel)
		PanelEaser.ease_out(_shade, Vector2.ZERO)
	_open_panel = null
	_lay_out_news()
	_cursor.enabled = true
	_comfort.give_keys_to(null)
	_queue_refresh()


## Closes the top thing, or offers a way out if nothing is open
func _step_back() -> void:
	if _enchanting.visible:
		_enchanting.step_back()
	elif _stall.visible:
		_on_packed_up()
	elif _open_panel == _rest_panel:
		_rest_panel.close()
	elif _open_panel != null:
		_close_panel()
	elif _comfort.close_top():
		return
	elif session.travel.is_walking():
		session.travel.stop_walking()
	else:
		_pause.open()


func _on_rest_wanted() -> void:
	if _rest_panel.is_asleep():
		return
	session.travel.stop_walking()
	_open(_rest_panel)
	_rest_panel.open(session)


func _on_rest_closed() -> void:
	_close_panel()
	_save()


## Doing anything else while asleep wakes the player first
func _wake_up() -> void:
	if _rest_panel.is_asleep():
		_rest_panel.close()


func _on_visit_wanted(spot: MapSpot) -> void:
	_wake_up()
	_close_panel()
	_on_picked_thing(spot)


## What a finished quest was about, told again
func _on_story_wanted(quest: QuestDefinition) -> void:
	_wake_up()
	var parts: PackedStringArray = []
	for choice in session.quests.choices_made(quest):
		for part: String in [choice.lore, choice.news]:
			if not part.is_empty():
				parts.append(part)
	_open(_notice)
	_notice.open(quest.title, "\n\n".join(parts), {"Close": _close_panel})


func _on_packed_up() -> void:
	PanelEaser.note_leaving()
	_stall.hide()
	_cursor.enabled = true
	_comfort.give_keys_to(null)
	_lay_out()
	_curtain.lift()
	_queue_refresh()
	_save()


func _on_enchant_wanted(carried: CarriedGoods) -> void:
	_wake_up()
	_close_panel()
	session.travel.stop_walking()
	_enchanted_item = carried
	_cursor.enabled = false
	_curtain.lift()
	_enchanting.show()
	_lay_out_news()
	var already_in: Dictionary[ReagentDefinition, int] = {}
	if carried.design != null:
		already_in = carried.design.cost()
	_enchanting.set_already_in(already_in)
	_enchanting.open(
		carried.goods.display_name,
		_brief_for(carried),
		session.board_for(carried),
		session.reagents_for(carried),
		session.run.designs
	)


## What is on an item already, and what people who asked for this kind of item want on it
func _brief_for(carried: CarriedGoods) -> String:
	var out: PackedStringArray = []
	if carried.design != null:
		out.append(ALREADY_ENCHANTED % carried.enchantments_text())
	for quest in session.quests.met_quests():
		var step := session.quests.step_of(quest)
		if step != null:
			for choice in step.choices:
				_add_wish(out, quest.person, choice.wanted, carried)
	for request in session.run.requests:
		_add_wish(out, request.need.person, request.need.wanted, carried)
	return ". ".join(out) + "." if not out.is_empty() else ""


func _add_wish(
	lines: PackedStringArray, person: PersonDefinition, wanted: WantedGoods, carried: CarriedGoods
) -> void:
	if wanted != null and wanted.wish != null and wanted.is_right_kind(carried.goods):
		lines.append("%s wants %s" % [person.display_name, wanted.wish.describe()])


func _on_enchanted(design: EnchantingDesign) -> void:
	_close_enchanting()
	session.enchant(_enchanted_item, design)
	_tell("You made this: %s." % _enchanted_item.describe().to_lower())
	_save()


func _close_enchanting() -> void:
	PanelEaser.note_leaving()
	_enchanting.hide()
	_lay_out_news()
	_cursor.enabled = true
	_curtain.lift()
	_queue_refresh()


func _show_win() -> void:
	var run := session.run
	_open(_notice)
	(
		_notice
		. open(
			"The house is yours",
			(
				"You bought it at %s on day %d. Quests finished: %d of %d. Things sold: %d. Gold earned: %s."
				% [
					TownClock.clock_text(run.house_bought_at),
					session.day(),
					session.quests.done_count(),
					town.live_quests().size(),
					run.sold,
					CandlelitStyles.number(run.earned)
				]
			),
			{"Keep playing": _close_panel, "Start a new run": _start_again}
		)
	)
	_save()


func _leave() -> void:
	if _keeper.save(TownSlot.Kind.AUTO) != OK:
		_tell(TownKeeper.FAILED)
		return
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var backdrop := ColorRect.new()
	backdrop.color = CandlelitStyles.NIGHT
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	_map = TownMap.new()
	_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_map)
	_hud = TownHud.new()
	add_child(_hud)
	_hud.show_layout(Settings.interface.hud)
	# Under the shade, as they do nothing while a panel is open
	_switches = _build_switches()
	_shade = ColorRect.new()
	_shade.color = Color(CandlelitStyles.NIGHT, 0.6)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_force_pass_scroll_events = false
	_shade.hide()
	_map.add_child(_shade)
	_centre = CenterContainer.new()
	_centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_map.add_child(_centre)
	_place_panel = PlacePanel.new()
	_quest_panel = QuestPanel.new()
	_rest_panel = RestPanel.new()
	_notice = TownNotice.new()
	for panel: Control in [_place_panel, _quest_panel, _rest_panel, _notice]:
		_centre.add_child(panel)
		panel.hide()
		panel.minimum_size_changed.connect(_on_panel_resized.bind(panel))
	_enchanting = EnchantingScreen.new()
	add_child(_enchanting)
	_enchanting.hide()
	_stall = StallScreen.new()
	_stall.table = stall_table
	add_child(_stall)
	_stall.hide()
	_news = TownNews.new()
	add_child(_news)
	_cursor = TownCursor.new(_map)
	add_child(_cursor)
	_cursor.picked_thing.connect(_on_picked_thing)
	_cursor.picked_ground.connect(_on_picked_ground)
	_cursor.stopped.connect(_on_stopped)
	_cursor.wants_grid.connect(_on_grid_toggled)
	_cursor.wants_whole.connect(_show_whole)
	_cursor.wants_zoom.connect(_on_zoom_wanted)
	_cursor.wants_sidebar.connect(_on_toggle_wanted)
	_hud.moved.connect(_lay_out)
	_hud.ledger.wants_rest.connect(_on_rest_wanted)
	_hud.ledger.wants_menu.connect(_leave)
	_hud.drawer_moved.connect(_sounds.play_drawer)
	_hud.ledger.wants_to_enchant.connect(_on_enchant_wanted)
	_hud.ledger.wants_to_visit.connect(_on_visit_wanted)
	_hud.ledger.wants_story.connect(_on_story_wanted)
	_place_panel.closed.connect(_close_panel)
	_place_panel.wants_rest.connect(_on_rest_wanted)
	_stall.packed_up.connect(_on_packed_up)
	_quest_panel.closed.connect(_close_panel)
	_rest_panel.closed.connect(_on_rest_closed)
	_enchanting.enchanted.connect(_on_enchanted)
	_enchanting.put_away.connect(_close_enchanting)
	_sounds.watch(
		[_place_panel, _quest_panel, _rest_panel, _notice], _rest_panel, _stall, _enchanting
	)
	_build_comfort()
	_lay_out()


func _build_saving() -> void:
	_keeper = TownKeeper.new(slots)
	_keeper.is_on = saves_progress
	add_child(_keeper)
	_keeper.autosaved.connect(_news.saved_sign.tell)
	_pause = TownPause.new(_keeper)
	add_child(_pause)


func _build_comfort() -> void:
	_comfort = TownComfort.new(_map, _hud, _stall, _cursor)
	_comfort.ring = KeyRing.new()
	_curtain = Curtain.new()
	add_child(_curtain)
	add_child(_comfort)
	# The ring comes last, so a key it uses goes no further
	add_child(_comfort.ring)
	_comfort.build_buttons(_switches, _map)
	_comfort.wants_back.connect(_step_back)
	_comfort.wants_to_use.connect(_use_nearest)
	_comfort.wants_to_go.connect(_on_visit_wanted)
	_comfort.is_too_tired.connect(_on_rest_wanted)
	_comfort.says.connect(_tell)
	_comfort.list.visibility_changed.connect(_lay_out_news)
	_comfort.list.resized.connect(_lay_out_news)
	_switches.resized.connect(_lay_out)


## The small buttons in the bottom corner of the map
func _build_switches() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(
		Control.PRESET_BOTTOM_RIGHT, Control.PRESET_MODE_MINSIZE, SWITCHES_MARGIN
	)
	row.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_map.add_child(row)
	_song_button = CandlelitStyles.add_button(row, "Next song", _music.skip)
	_music.track_changed.connect(_on_track_changed)
	_on_track_changed(_music.current())
	var music_button := CandlelitStyles.add_button(row, "Music", _music.toggle)
	music_button.toggle_mode = true
	music_button.set_pressed_no_signal(_music.is_on())
	_whole_button = CandlelitStyles.add_button(
		row, "Whole map", func() -> void: _show_whole(not _map.shows_whole)
	)
	_whole_button.toggle_mode = true
	_whole_button.tooltip_text = "M, or the mouse wheel. Click anywhere on it to walk there."
	_grid_button = CandlelitStyles.add_button(row, "Grid", _on_grid_toggled)
	_grid_button.toggle_mode = true
	_grid_button.tooltip_text = "G. Each square is %d minutes on a road." % TownMap.GRID_MINUTES
	return row


func _on_track_changed(track: MusicTrack) -> void:
	_song_button.disabled = not _music.is_on()
	_song_button.tooltip_text = track.credit() if track != null else ""
