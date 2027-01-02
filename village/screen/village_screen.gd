class_name VillageScreen
extends Control

## The opening of the game: the uncle's shop by day, and the village once it has closed. It shows
## one picture at a time, opens the enchanting, and saves. The rules are in VillageSession.

const MAIN_MENU_SCENE := "res://menus/main_menu.tscn"
const SAVE_SECONDS := 1.0
const SAVED := "Saved."
const FAILED := "Couldn’t save. Your last save is still safe."
const START_AGAIN := "Start the village again"
## The free part of the inspecting desk, between the plaque and the tray
const DESK_SIDE := Vector4(1090, 0, 370, 0)
## What to do next, told once each on the first day
const TIPS: Dictionary[StringName, String] = {
	&"serve":
	"Take what they put down to do it. Click the card to check it, or ring the bell to say no.",
	&"inspect":
	"Drag things onto the desk. Put the item in the tray to do it, or hand it back to say no.",
	&"enchant": "Click the enchanting table.",
	&"give": "It’s ready. Click the counter to hand it over.",
	&"close": "Nobody else is coming today. Click the door to close the shop.",
	&"village": "Click a place to go there. Sleep at the shop.",
}

@export var village: VillageDefinition
@export var art: ShopArt

var session: VillageSession
## Off in tests, so they don't touch the player's save
var saves_progress := true
var save := VillageSave.new()
var shop: ShopStage
var inspecting: InspectingStage
var map: VillageMapStage
var place: PlaceStage
var enchanting := EnchantingScreen.new()
var cursor := VillageCursor.new()

var _news := TownNews.new()
var _curtain := Curtain.new()
var _pause := PauseMenu.new()
var _confirm := ConfirmationDialog.new()
var _saving := Timer.new()
var _told: Array[StringName] = []


func _ready() -> void:
	theme = CandlelitStyles.THEME
	Settings.register_theme(theme)
	_build_ui()
	start(save.read() if saves_progress else null)


func start(run: VillageRun, luck: int = 0) -> void:
	session = VillageSession.new(village, run, luck)
	session.changed.connect(_on_changed)
	session.announced.connect(_news.tell)
	session.said.connect(_on_said)
	_told.clear()
	for stage: VillageStage in [shop, map]:
		stage.show_session(session)
	_show(shop)
	if not session.is_shop_open() and run != null:
		_show(map)


## The candle for how much of somebody's patience is left, from 1 down to 0
static func candle_for(from: ShopArt, patience: float) -> Texture2D:
	return from.candles[roundi(patience * (from.candles.size() - 1))]


func current_stage() -> VillageStage:
	return cursor.stage


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_save_now()


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"ui_cancel"):
		return
	get_viewport().set_input_as_handled()
	if enchanting.visible:
		enchanting.step_back()
	elif place.visible:
		_show(map)
	elif inspecting.visible and inspecting.is_comparing:
		inspecting.compare(false)
	elif inspecting.visible:
		_show(shop)
	else:
		_pause.open()


func _show(stage: VillageStage) -> void:
	for each: VillageStage in [shop, inspecting, map, place]:
		each.visible = each == stage
	cursor.stage = stage
	stage.refresh()
	_news.hush()
	_news.lay_out(DESK_SIDE if stage == inspecting else Vector4.ZERO, stage != inspecting)
	_curtain.lift()
	_give_tips()


func _on_changed() -> void:
	if not enchanting.visible:
		cursor.stage.refresh()
		cursor.look_again()
	_give_tips.call_deferred()
	if saves_progress:
		_saving.start(SAVE_SECONDS)


func _give_tips() -> void:
	if session.run.day > 1 or enchanting.visible:
		return
	var job := session.run.job
	if not session.is_shop_open():
		if map.visible:
			_tell_once(&"village")
	elif inspecting.visible:
		_tell_once(&"inspect")
	elif job != null:
		_tell_once(&"give" if job.is_finished() else &"enchant")
	elif session.can_close():
		_tell_once(&"close")
	elif shop.served() != null:
		_tell_once(&"serve")


func _tell_once(tip: StringName) -> void:
	if tip not in _told:
		_told.append(tip)
		_news.tell(TIPS[tip])


func _on_inspect_wanted(visitor: ShopOrder) -> void:
	inspecting.open(session, visitor)
	_show(inspecting)
	SoundPlayer.play(Sounds.PANEL_OPEN)


func _on_said(visitor: ShopOrder, _text: String) -> void:
	# Somebody can't be talked to any more once they leave
	if inspecting.visible and visitor == inspecting.visitor:
		inspecting.visitor = null


func _on_enchant_wanted() -> void:
	var job := session.run.job
	cursor.is_enabled = false
	# Nobody's candle burns meanwhile
	shop.process_mode = Node.PROCESS_MODE_DISABLED
	enchanting.show()
	_news.hush()
	_curtain.lift()
	enchanting.open(
		job.goods.display_name,
		"%s wants %s." % [job.person_name, job.shape.display_name],
		session.bench.board_for(job),
		session.bench.reagent_stock(),
		session.run.designs
	)


func _on_enchanted(design: EnchantingDesign) -> void:
	var job := session.run.job
	var problem := session.bench.enchant(job, design)
	if problem.is_empty():
		_close_enchanting()
		_news.tell("%s is ready. Give it to %s." % [job.goods.display_name, job.person_name])
	else:
		_news.tell(problem)


func _close_enchanting() -> void:
	enchanting.hide()
	shop.process_mode = Node.PROCESS_MODE_INHERIT
	cursor.is_enabled = true
	_curtain.lift()
	cursor.stage.refresh()
	_give_tips()


func _go_outside() -> void:
	map.start_at_home()
	_show(map)


func _on_visit_wanted(wanted: VillagePlace) -> void:
	place.open(session, wanted)
	_show(place)
	SoundPlayer.play(Sounds.PANEL_OPEN)


func _on_sleep_wanted() -> void:
	session.open_next_day()
	_show(shop)
	_news.tell("Day %d" % session.run.day)
	SoundPlayer.play(Sounds.WAKING_UP)


func _save_now() -> void:
	_saving.stop()
	if saves_progress and session != null and save.write(session.run) != OK:
		_news.tell(FAILED)


func _on_save_wanted() -> void:
	_pause.show_status(SAVED if save.write(session.run) == OK else FAILED)


func _on_leave_wanted(to_desktop: bool) -> void:
	if saves_progress and save.write(session.run) != OK:
		_pause.show_status(FAILED)
	elif to_desktop:
		get_tree().quit()
	else:
		get_tree().paused = false
		get_tree().change_scene_to_file(MAIN_MENU_SCENE)


func _on_start_again() -> void:
	_pause.close()
	start(null)
	_save_now()


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var backdrop := ColorRect.new()
	backdrop.color = CandlelitStyles.NIGHT
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	shop = ShopStage.new(art)
	inspecting = InspectingStage.new(art)
	map = VillageMapStage.new(art)
	place = PlaceStage.new(art)
	for stage: VillageStage in [shop, inspecting, map, place]:
		stage.hide()
		stage.wants_menu.connect(_pause.open)
		add_child(stage)
	add_child(cursor)
	add_child(enchanting)
	enchanting.hide()
	add_child(_news)
	_news.lay_out(Vector4.ZERO, true)
	add_child(_curtain)
	_build_pause()
	shop.wants_to_enchant.connect(_on_enchant_wanted)
	shop.wants_to_inspect.connect(_on_inspect_wanted)
	shop.went_out.connect(_go_outside)
	shop.came_to_counter.connect(_give_tips)
	inspecting.left.connect(_show.bind(shop))
	map.wants_to_visit.connect(_on_visit_wanted)
	map.wants_to_sleep.connect(_on_sleep_wanted)
	place.left.connect(_show.bind(map))
	enchanting.enchanted.connect(_on_enchanted)
	enchanting.put_away.connect(_close_enchanting)
	_saving.one_shot = true
	_saving.timeout.connect(_save_now)
	add_child(_saving)


func _build_pause() -> void:
	add_child(_pause)
	_pause.theme = CandlelitStyles.THEME
	_pause.add_choice(START_AGAIN, _confirm.popup_centered)
	_pause.save_requested.connect(_on_save_wanted)
	_pause.quit_to_main_menu_requested.connect(_on_leave_wanted.bind(false))
	_pause.quit_game_requested.connect(_on_leave_wanted.bind(true))
	_confirm.title = START_AGAIN
	_confirm.dialog_text = "This replaces your village run."
	_confirm.ok_button_text = "Start again"
	_confirm.confirmed.connect(_on_start_again)
	_confirm.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_confirm)
