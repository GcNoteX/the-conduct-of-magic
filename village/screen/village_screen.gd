class_name VillageScreen
extends Control

## The opening of the game: the uncle's shop by day, and the village once it has closed. It shows
## one picture at a time, opens the enchanting for an order, and saves. The rules are in
## VillageSession.

const MAIN_MENU_SCENE := "res://menus/main_menu.tscn"
const SAVE_SECONDS := 1.0
const SAVED := "Saved."
const FAILED := "Couldn’t save. Your last save is still safe."
## How much of the width of the shop the board and the cord take
const BOARD_PART := 0.22
const CORD_PART := 0.44
const START_AGAIN := "Start the village again"
## What to do next, told once each on the first day
const TIPS: Dictionary[StringName, String] = {
	&"paper":
	"Read their paper and the board. Drag the paper to the cord to take the job, or back to them.",
	&"cord": "Click an order on the cord to enchant it.",
	&"ready": "Drag the finished item to whoever ordered it.",
	&"still": "There is still work on the cord. Click an order, or turn the sign to close.",
	&"close": "Nobody else is coming today. Turn the sign to close the shop.",
	&"village": "The village is open to you. Visit whoever has a light on, then go home to sleep.",
}

@export var village: VillageDefinition
@export var art: ShopArt

var session: VillageSession
## Off in tests, so they don't touch the player's save
var saves_progress := true
var save := VillageSave.new()
var shop: ShopStage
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
var _enchanted: ShopOrder


func _ready() -> void:
	theme = CandlelitStyles.THEME
	Settings.register_theme(theme)
	_build_ui()
	start(save.read() if saves_progress else null)


func start(run: VillageRun, luck: int = 0) -> void:
	session = VillageSession.new(village, run, luck)
	session.changed.connect(_on_changed)
	session.announced.connect(_news.tell)
	_told.clear()
	for stage: VillageStage in [shop, map]:
		stage.show_session(session)
	_show(shop)
	if not session.is_shop_open() and run != null:
		_show(map)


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
	elif cursor.held != null:
		cursor.let_go()
	elif place.visible:
		_show(map)
	else:
		_pause.open()


func _show(stage: VillageStage) -> void:
	for each: VillageStage in [shop, map, place]:
		each.visible = each == stage
	cursor.stage = stage
	_lay_out_news()
	stage.refresh()
	_curtain.lift()
	_give_tips()


func _on_changed() -> void:
	# What is held may be about to change, such as a paper that was just given
	cursor.let_go()
	if not enchanting.visible:
		cursor.stage.refresh()
		cursor.look_again()
	_give_tips.call_deferred()
	if saves_progress:
		_saving.start(SAVE_SECONDS)


func _give_tips() -> void:
	if session.run.day > 1 or enchanting.visible:
		return
	var orders := session.run.orders
	if not session.is_shop_open():
		if map.visible:
			_tell_once(&"village")
	elif session.is_collecting():
		_tell_once(&"ready")
	elif session.is_deciding():
		_tell_once(&"paper")
	elif session.can_close():
		_tell_once(&"close" if orders.is_empty() else &"still")
	elif not orders.is_empty():
		_tell_once(&"cord")


func _tell_once(tip: StringName) -> void:
	if tip not in _told:
		_told.append(tip)
		_news.tell(TIPS[tip])


func _on_enchant_wanted(order: ShopOrder) -> void:
	if not session.bench.has_item_for(order):
		_news.tell("You need %s first. The smith has them." % order.goods.counted(1))
		SoundPlayer.play(Sounds.OFFER_WRONG)
		return
	_enchanted = order
	cursor.is_enabled = false
	enchanting.show()
	_lay_out_news()
	_curtain.lift()
	enchanting.open(
		order.goods.display_name,
		"%s wants %s." % [order.person_name, order.shape.display_name],
		session.bench.board_for(order),
		session.bench.reagent_stock(),
		session.run.designs
	)


func _on_enchanted(design: EnchantingDesign) -> void:
	var problem := session.bench.enchant(_enchanted, design)
	if problem.is_empty():
		_close_enchanting()
		_news.tell("%s is ready." % _enchanted.goods.display_name)
	else:
		_news.tell(problem)


func _close_enchanting() -> void:
	enchanting.hide()
	_lay_out_news()
	cursor.is_enabled = true
	_curtain.lift()
	cursor.stage.refresh()
	_give_tips()


func _on_visit_wanted(wanted: VillagePlace) -> void:
	place.open(session, wanted)
	_show(place)
	SoundPlayer.play(Sounds.PANEL_OPEN)


func _on_sleep_wanted() -> void:
	_news.tell("Day %d" % (session.run.day + 1))
	session.open_next_day()
	_show(shop)
	SoundPlayer.play(Sounds.WAKING_UP)


## News goes at the top, and in the shop it stays between the board and the cord
func _lay_out_news() -> void:
	var around := Vector2.ZERO
	if cursor.stage == shop and not enchanting.visible:
		around = Vector2(BOARD_PART, CORD_PART) * size.x
	_news.lay_out(Vector4(around.x, 0.0, around.y, 0.0), true)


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
	map = VillageMapStage.new(art)
	place = PlaceStage.new(art)
	for stage: VillageStage in [shop, map, place]:
		stage.hide()
		add_child(stage)
	add_child(cursor)
	add_child(enchanting)
	enchanting.hide()
	add_child(_news)
	add_child(_curtain)
	_build_pause()
	shop.wants_to_enchant.connect(_on_enchant_wanted)
	shop.wants_menu.connect(_pause.open)
	shop.went_out.connect(_show.bind(map))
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
