extends GutTest

## What people ran into while playing the town for the first time, so that it stays fixed

const TOWN := preload("res://town/content/town.tres")
const RUNS_FOLDER := "user://test_playtest_runs"
const MOST_NEWS_HEIGHT := 130.0
const SHAPES: Array[String] = ["mending", "flaming_blade", "warding", "tempering"]

var stage: TownStage
var screen: TownScreen


func before_each() -> void:
	TownStage.use_default_settings()
	stage = TownStage.create(self)
	screen = stage.screen


func after_all() -> void:
	TownStage.restore_settings()


func test_nobody_is_left_standing_at_a_new_stall() -> void:
	for layout: int in InterfacePreferences.Stall.size():
		Settings.interface.stall = layout as InterfacePreferences.Stall
		stage.open_stall(TOWN.stalls[0].visitors[0])
		assert_true(screen._stall._figure.visible)
		stage.press_key(KEY_ESCAPE)
		stage.use(TOWN.stalls[1])
		assert_false(screen._stall._figure.visible, "the last visitor is gone")
		screen._on_packed_up()
	Settings.interface.stall = InterfacePreferences.Stall.BUBBLE
	stage.use(TOWN.stalls[0])
	var view: BubbleStallView = screen._stall.view()
	assert_false(view._bubble.has_tail, "the instructions aren't spoken by anybody")


func test_the_town_opens_in_every_layout() -> void:
	for layout: int in InterfacePreferences.Hud.size():
		Settings.interface.hud = layout as InterfacePreferences.Hud
		var fresh := TownStage.create(self).screen
		assert_eq(fresh._hud.view(), fresh._hud.views[layout])


func test_prompts_are_clear_of_the_player_and_each_other() -> void:
	for text_scale: float in [1.0, 1.3]:
		Settings.set_text_scale(text_scale)
		var quest := TOWN.quests[0]
		var spots: Array[MapSpot] = [quest, stage.place(&"market"), stage.place(&"inn")]
		for spot in spots:
			for from: Vector2 in [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.ZERO]:
				screen.session.run.position = spot.position + from * 12.0
				screen._map.show_session(screen.session)
				await wait_process_frames(3)
				var player := MapPainter.pin_box(
					screen._map.to_screen(screen.session.run.position), TownMap.PLAYER_RADIUS
				)
				var here: Array[Rect2] = []
				for label in screen._map._labels:
					if label[0] == spot:
						here.append(label[1])
				assert_gt(here.size(), 0, "there is a prompt")
				for i in here.size():
					assert_false(here[i].intersects(player), "the player isn't over it")
					for other in here.slice(i + 1):
						assert_false(here[i].intersects(other), "nor is its name")


func test_the_time_is_not_over_a_panel() -> void:
	for text_scale: float in [1.0, 1.3]:
		Settings.set_text_scale(text_scale)
		for layout: int in [0, 2]:
			Settings.interface.hud = layout as InterfacePreferences.Hud
			for id: StringName in [&"market", &"camp"]:
				stage.use(stage.place(id))
				await wait_process_frames(4)
				var view := screen._hud.view()
				var corner := Rect2(
					stage.size.x - view.corner_size().x, 0.0, 999.0, view.corner_size().y
				)
				assert_false(
					corner.intersects(screen._place_panel.get_global_rect()),
					"%s in layout %d at %.1f" % [id, layout, text_scale]
				)
				screen._close_panel()


func test_news_never_covers_a_button() -> void:
	stage.give("iron_ring", "mending")
	for text_scale: float in [1.0, 1.3]:
		Settings.set_text_scale(text_scale)
		for layout: int in InterfacePreferences.Hud.size():
			Settings.interface.hud = layout as InterfacePreferences.Hud
			for part: HudView.Part in HudView.Part.size():
				var what := "layout %d with %d at %.1f" % [layout, part, text_scale]
				screen._hud.open(part)
				await _check_news(what)
				stage.press_key(KEY_L)
				await _check_news(what + " and the list")
				stage.press_key(KEY_L)
				stage.use(stage.place(&"market"))
				await _check_news(what + " in the market")
				screen._close_panel()
		for layout: int in InterfacePreferences.Stall.size():
			Settings.interface.stall = layout as InterfacePreferences.Stall
			stage.open_stall(TOWN.stalls[0].visitors[0])
			await _check_news("stall %d at %.1f" % [layout, text_scale])
			screen._on_packed_up()
		screen._on_enchant_wanted(screen.session.run.bag.contents[0])
		await _check_news("enchanting at %.1f" % text_scale)
		screen._close_enchanting()


func test_going_somewhere_wakes_the_player() -> void:
	var ring := stage.give("iron_ring", "mending")
	for action: Callable in [
		screen._on_visit_wanted.bind(stage.place(&"library")), screen._on_enchant_wanted.bind(ring)
	]:
		screen._on_rest_wanted()
		screen._rest_panel._toggle()
		action.call()
		assert_false(screen._rest_panel.is_asleep())
		assert_null(screen._open_panel)
		assert_true(screen.session.travel.is_walking() or screen._enchanting.visible)
		screen.session.travel.stop_walking()


func test_the_pause_menu_goes_away_behind_the_settings() -> void:
	var menu := PauseMenu.new()
	menu.process_mode = Node.PROCESS_MODE_ALWAYS
	stage.add_child(menu)
	menu.show()
	menu._open_settings()
	assert_null(stage.button("Resume", menu))
	menu.find_children("*", "SettingsMenu", true, false)[0].closed.emit()
	await wait_process_frames(2)
	assert_not_null(stage.button("Resume", menu))


func test_the_list_of_runs_has_the_text_size_and_trims_names() -> void:
	# As after a restart, before the town was open
	Settings._base_sizes.erase(CandlelitStyles.THEME)
	var slots := TownSlots.new(RUNS_FOLDER, "")
	var slot := slots.make_new()
	slot.write(TownSaveFile.for_run(screen.session.run), TownSlot.Kind.HAND)
	slot.rename("W".repeat(TownSlot.LONGEST_NAME))
	var runs := RunsMenu.new(slots)
	stage.add_child(runs)
	assert_has(Settings._base_sizes, CandlelitStyles.THEME)
	var card: RunCard = runs._list.get_child(0)
	await wait_process_frames(2)
	var title: Label = card._name_row.get_child(0)
	assert_eq(title.text_overrun_behavior, TextServer.OVERRUN_TRIM_ELLIPSIS)
	assert_lte(card.size.x, runs._list.size.x)
	slots.remove(slot)


func test_a_hint_is_clear_of_the_small_buttons() -> void:
	var map := screen._map
	screen._cursor.enabled = false
	screen._cursor.set_process(false)
	map.point_at(stage.place(&"library"), "Library\n5 min, 1 energy")
	map._is_following = false
	map._looking_at = (
		stage.place(&"library").position - Vector2(0, (map.size.y / 2.0 - 90.0) / map.zoom())
	)
	await wait_process_frames(2)
	assert_lte(map._hint.get_global_rect().end.y, screen._switches.get_global_rect().position.y)


func test_the_list_keeps_its_order() -> void:
	var list := screen._comfort.list
	var orders: Array = []
	for id: StringName in [&"market", &"camp", &"library"]:
		screen.session.run.position = stage.place(id).position
		list.open(screen.session)
		orders.append(list._rows.get_children().map(func(b: Button) -> String: return b.text))
	assert_eq(orders[1], orders[0])
	assert_eq(orders[2], orders[0])


func test_only_the_first_who_comes_back_asks_whether_it_is_made() -> void:
	var session := screen.session
	session.run.minutes = 600.0
	var spot := TOWN.stalls[0]
	for need: VisitorNeed in spot.visitors.slice(0, 3):
		_give_match(need)
		var written := StallRequest.new()
		written.need = need
		written.spot = spot
		session.run.requests.append(written)
	var stall := StallSession.new(session, spot)
	var said: Array[String] = []
	for i in 3:
		stall._clear_visitor()
		stall._arrive()
		assert_not_null(stall.request)
		said.append("" if stall.speech == stall.visitor.words else stall.speech)
		session.run.requests.erase(stall.request)
	assert_eq(said, [StallSession.CAME_BACK, "", ""] as Array[String])


func test_the_price_is_explained() -> void:
	var need := TOWN.stalls[0].visitors[0]
	for layout: int in InterfacePreferences.Stall.size():
		Settings.interface.stall = layout as InterfacePreferences.Stall
		screen.start(null)
		var ware := _give_match(need)
		var extra := PlacedEnchantment.new()
		for shape in TOWN.shape_worth:
			if shape not in ware.design.shapes():
				extra.shape = shape
		ware.design.placed.append(extra)
		var stall := stage.open_stall(need)
		stall.request = StallRequest.new()
		var worth := screen.session.town.worth_of(ware)
		var price := (
			(worth - TOWN.shape_worth[extra.shape] / 2.0)
			* (100.0 + need.tip + StallSession.MADE_TO_ORDER)
			/ 100.0
		)
		stall.offer(ware)
		assert_eq(stall.price_paid, roundi(price), "what it says adds up")
		var said := " ".join(stage.texts(screen._stall.view()))
		assert_string_contains(said, "Worth %d gold." % worth)
		assert_string_contains(said, "Only half for %s" % extra.shape.display_name)
		assert_string_contains(said, "%d%% more, as you made it" % StallSession.MADE_TO_ORDER)
		assert_eq(said.contains("%d%% on top as a tip." % need.tip), need.tip > 0)
		screen._on_packed_up()


func test_heated_is_explained() -> void:
	var carried := CarriedGoods.create(stage.goods("steel_ring"))
	carried.design = EnchantingDesign.new()
	carried.design.essence = carried.goods.essence
	carried.design.traits = carried.goods.essence.traits.duplicate()
	assert_string_contains(carried.explain(), "Heated: at least 7 triangles touching fire are lit.")


func test_hurrying_is_mentioned_once() -> void:
	assert_false(Settings.interface.knows_hurrying)
	screen._on_picked_thing(stage.place(&"camp"))
	assert_true(Settings.interface.knows_hurrying)
	assert_eq(screen._news._toast._text.text, TownComfort.HURRY_HINT)
	screen._news._toast._text.text = ""
	screen._on_picked_thing(stage.place(&"camp"))
	assert_eq(screen._news._toast._text.text, "")


func test_all_names_and_prices_show_at_the_stall() -> void:
	for text_scale: float in [1.0, 1.3]:
		Settings.set_text_scale(text_scale)
		screen.start(null)
		var ware := stage.give("iron_amulet", SHAPES[0])
		for shape: String in SHAPES.slice(1, 3):
			var placed := PlacedEnchantment.new()
			placed.shape = load("res://enchanting/content/enchantments/%s.tres" % shape)
			ware.design.placed.append(placed)
		stage.open_stall(TOWN.stalls[0].visitors[0])
		for layout: int in InterfacePreferences.Stall.size():
			Settings.interface.stall = layout as InterfacePreferences.Stall
			await wait_process_frames(5)
			var view := screen._stall.view()
			assert_has(stage.texts(view), StallView.price_text(screen.session, ware))
			for label: Label in view.find_children("*", "Label", true, false):
				if label.text == ware.enchantments_text():
					assert_eq(label.get_visible_line_count(), label.get_line_count())
					var button := label.get_parent()
					while button is not Button:
						button = button.get_parent()
					assert_true(
						(button as Button).get_global_rect().encloses(label.get_global_rect()),
						"stall %d at %.1f" % [layout, text_scale]
					)
			screen._stall.hide()
			screen._stall.show()


func test_the_answers_of_the_bubble_stay_in_place() -> void:
	Settings.interface.stall = InterfacePreferences.Stall.BUBBLE
	var need := TOWN.stalls[0].visitors[0]
	var ware := _give_match(need)
	var stall := stage.open_stall(need)
	var view: BubbleStallView = screen._stall.view()
	await wait_process_frames(4)
	var before := view._replies.get_global_rect()
	stall.offer(ware)
	await wait_process_frames(4)
	assert_eq(view._replies.get_global_rect(), before)
	assert_gt(view._bubble.get_global_rect().position.y, 0.0)


func _check_news(what: String) -> void:
	screen._tell(TownComfort.HURRY_HINT)
	screen._news.saved_sign.tell("")
	await wait_seconds(0.35)
	var signs: Array[Rect2] = [
		screen._news._toast.get_global_rect(), screen._news.saved_sign.get_global_rect()
	]
	for button: BaseButton in screen.find_children("*", "BaseButton", true, false):
		# What lies under the stall isn't seen
		if not button.is_visible_in_tree():
			continue
		if screen._stall.visible and not screen._stall.is_ancestor_of(button):
			continue
		if screen._enchanting.visible and not screen._enchanting.is_ancestor_of(button):
			continue
		for covering in signs:
			if covering.intersects(button.get_global_rect()):
				fail_test("%s: news over “%s”" % [what, button.get("text")])
	assert_true(Rect2(Vector2.ZERO, stage.size).encloses(signs[0]), what)
	assert_lt(signs[0].size.y, MOST_NEWS_HEIGHT, what)


## Something in the bag that does for a visitor
func _give_match(need: VisitorNeed) -> CarriedGoods:
	for id: String in ["iron_ring", "iron_dagger", "iron_amulet", "iron_shield"]:
		for shape in SHAPES:
			var carried := stage.give(id, shape)
			if need.wanted.is_met_by(carried):
				return carried
			screen.session.run.bag.contents.erase(carried)
	fail_test("nothing single would do for %s" % need.id)
	return null
