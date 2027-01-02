extends GutTest

## The layouts of the HUD and the stall: each of them can do everything, they switch at once, and
## they fit on every screen

const TOWN := preload("res://town/content/town.tres")
const SIZES: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(2560, 1080), Vector2i(1920, 1200)]

var stage: TownStage
var screen: TownScreen


func before_each() -> void:
	TownStage.use_default_settings()
	_open_stage(Vector2i(1920, 1080))


func after_all() -> void:
	TownStage.restore_settings()


func test_todays_layouts_come_first() -> void:
	assert_true(screen._hud.view() is SidebarView)
	assert_true(screen._stall.view() is CardStallView)


func test_a_key_goes_through_the_layouts() -> void:
	var seen: Array[HudView] = []
	for i in InterfacePreferences.Hud.size():
		seen.append(screen._hud.view())
		stage.press_key(KEY_F2)
	assert_eq(seen, screen._hud.views)
	assert_eq(screen._hud.view(), seen[0], "and around again")
	stage.use(TOWN.stalls[0])
	stage.press_key(KEY_F2)
	assert_true(screen._stall.view() is BubbleStallView, "at a stall it changes the stall")
	assert_eq(screen._hud.view(), seen[0])


func test_every_hud_can_do_everything() -> void:
	var run := screen.session.run
	screen.session.quests.meet(TOWN.quests[0])
	for layout: int in InterfacePreferences.Hud.size():
		Settings.interface.hud = layout as InterfacePreferences.Hud
		var name_of_it := InterfacePreferences.Hud.keys()[layout] as String
		run.bag.contents.clear()
		run.bag.add(stage.goods("iron_ring"))
		run.gold = 321 + layout
		screen._hud.show_session(screen.session)
		await wait_process_frames(2)
		var view := screen._hud.view()
		var words := " ".join(stage.texts(view))
		assert_string_contains(words, "8:00", name_of_it)
		assert_string_contains(words, str(run.gold), name_of_it)
		assert_string_contains(words, "100 energy", name_of_it)
		# The bag: pick something and enchant it
		stage.press_key(KEY_B)
		assert_not_null(view.open_drawer(), name_of_it)
		await wait_seconds(0.3)
		screen._hud.ledger.pick(run.bag.contents[0])
		stage.button("Enchant", view).pressed.emit()
		assert_true(screen._enchanting.visible, name_of_it)
		screen._close_enchanting()
		# The quests: walk to somebody
		stage.press_key(KEY_J)
		await wait_process_frames(2)
		var quest := TOWN.quests[0]
		var job := _button_with(quest.title, view)
		assert_not_null(job, name_of_it)
		job.pressed.emit()
		assert_true(screen.session.travel.is_walking(), name_of_it)
		screen.session.travel.stop_walking()
		# Resting, and a way out
		stage.button("Rest here", view).pressed.emit()
		assert_eq(screen._open_panel, screen._rest_panel, name_of_it)
		screen._close_panel()
		assert_not_null(stage.button("Save and leave", view), name_of_it)
		screen._hud.open(HudView.Part.NONE)
		await wait_seconds(0.3)


func test_switching_keeps_what_is_open_and_picked() -> void:
	var ring := stage.give("iron_ring", "mending")
	screen._hud.open(HudView.Part.BAG)
	screen._hud.ledger.pick(ring)
	for layout: int in [1, 2, 0]:
		Settings.interface.hud = layout as InterfacePreferences.Hud
		assert_eq(screen._hud.part(), HudView.Part.BAG)
		assert_eq(screen._hud.ledger.picked, ring)
		assert_not_null(stage.button("Enchant", screen._hud.view()))
	var visible_views := screen._hud.views.filter(func(v: HudView) -> bool: return v.visible)
	assert_eq(visible_views.size(), 1)


func test_switching_and_resizing_in_the_middle_of_a_slide() -> void:
	stage.use(stage.place(&"market"))
	for i in 12:
		stage.press_key(KEY_F2)
		screen._hud.open(HudView.Part.NONE if i % 3 == 0 else HudView.Part.BAG)
		stage.size = SIZES[i % SIZES.size()]
		await wait_process_frames(2)
	await wait_seconds(0.5)
	_check_fits(screen._hud.view(), "the HUD")
	_check_fits(screen._place_panel, "the market")
	stage.press_key(KEY_ESCAPE)
	stage.press_key(KEY_ESCAPE)
	await wait_seconds(0.5)
	assert_null(screen._hud.view().open_drawer())
	assert_eq(screen._map.size.x, float(stage.size.x), "the map has all its room back")


func test_every_stall_can_do_everything() -> void:
	var need := TOWN.stalls[0].visitors[0]
	for layout: int in InterfacePreferences.Stall.size():
		Settings.interface.stall = layout as InterfacePreferences.Stall
		var name_of_it := InterfacePreferences.Stall.keys()[layout] as String
		screen.start(null)
		_give_match(need)
		var stall := stage.open_stall(need)
		var view := screen._stall.view()
		assert_has(stage.texts(screen._stall._words), "“%s”" % need.words, name_of_it)
		await stage.outlast_guards()
		stage.button("I don’t have that", view).pressed.emit()
		await stage.outlast_guards()
		stage.button("Write it down", view).pressed.emit()
		assert_eq(screen.session.run.requests.size(), 1, name_of_it)
		await stage.outlast_guards()
		stage.button("Wait for somebody else", view).pressed.emit()
		assert_eq(stall.phase, StallSession.Phase.WAITING, name_of_it)
		# Selling, with the button of the item
		stall = stage.open_stall(need)
		var gold := screen.session.run.gold
		var item := _item_button(view)
		assert_false(item.disabled, name_of_it)
		item.pressed.emit()
		assert_gt(screen.session.run.gold, gold, name_of_it)
		assert_has(stage.texts(view), "Sold for %d gold" % stall.price_paid, name_of_it)
		screen._on_packed_up()


func test_goods_can_be_dragged_onto_the_cloth() -> void:
	Settings.interface.stall = InterfacePreferences.Stall.BUBBLE
	var need := TOWN.stalls[0].visitors[0]
	_give_match(need)
	var stall := stage.open_stall(need)
	await wait_process_frames(3)
	var view: BubbleStallView = screen._stall.view()
	var from := _item_button(view).get_global_rect().get_center()
	# Letting go anywhere else puts it back
	await _drag(from, Vector2(960, 200))
	assert_eq(stall.phase, StallSession.Phase.TALKING)
	assert_eq(stall.tries_left, StallSession.TRIES)
	from = _item_button(view).get_global_rect().get_center()
	await _drag(from, view._cloth.get_global_rect().get_center())
	assert_eq(stall.phase, StallSession.Phase.LEAVING)
	assert_gt(stall.price_paid, 0)


func test_everything_fits_on_every_screen() -> void:
	for text_scale: float in [1.0, 1.3]:
		for stage_size in SIZES:
			stage.queue_free()
			_open_stage(stage_size)
			Settings.set_text_scale(text_scale)
			var what := "%s at %d%%" % [stage_size, roundi(text_scale * 100.0)]
			_fill_bag()
			for layout: int in InterfacePreferences.Hud.size():
				Settings.interface.hud = layout as InterfacePreferences.Hud
				for part: HudView.Part in [HudView.Part.QUESTS, HudView.Part.BAG]:
					screen._hud.open(part)
					await wait_seconds(0.35)
					_check_fits(screen._hud.view(), "%s, HUD %d" % [what, layout])
				stage.use(stage.place(&"market"))
				await wait_process_frames(4)
				_check_fits(screen._place_panel, "%s, the market in HUD %d" % [what, layout])
				var drawer := screen._hud.view().open_drawer()
				assert_false(
					drawer.get_global_rect().intersects(screen._place_panel.get_global_rect()),
					"%s, the market beside drawer %d" % [what, layout]
				)
				screen._close_panel()
				screen._hud.open(HudView.Part.NONE)
				stage.press_key(KEY_L)
				await wait_process_frames(3)
				_check_fits(screen._comfort.list, "%s, the list in HUD %d" % [what, layout])
				stage.press_key(KEY_L)
			stage.open_stall(TOWN.stalls[0].visitors[0])
			for layout: int in InterfacePreferences.Stall.size():
				Settings.interface.stall = layout as InterfacePreferences.Stall
				await wait_process_frames(4)
				_check_fits(screen._stall, "%s, stall %d" % [what, layout])


func test_the_settings_page_switches_layouts() -> void:
	Settings.set_text_scale(1.3)
	var menu: Control = preload("res://settings/settings_menu.tscn").instantiate()
	stage.add_child(menu)
	stage.button("Interface", menu).pressed.emit()
	await wait_process_frames(4)
	var page: InterfaceMenu = menu.find_children("*", "InterfaceMenu", true, false)[0]
	_check_fits(menu, "the page")
	assert_lt(page.size.y, 1000.0)
	page._hud.item_selected.emit(1)
	assert_true(screen._hud.view() is BarView)
	page._stall.item_selected.emit(2)
	assert_true(screen._stall.view() is ShelfStallView)
	page._switches[&"hurries"].toggled.emit(true)
	assert_true(Settings.interface.hurries)
	Settings.interface.hud = InterfacePreferences.Hud.KEEPSAKES
	assert_eq(page._hud.selected, 2, "the page shows what was changed elsewhere")
	# The settings pause the game behind them
	screen.process_mode = Node.PROCESS_MODE_DISABLED
	stage.press_key(KEY_ESCAPE)
	assert_true(stage.button("Interface", menu) != null, "Esc goes back to the settings")


func _open_stage(stage_size: Vector2i) -> void:
	stage = TownStage.create(self, stage_size)
	screen = stage.screen


func _fill_bag() -> void:
	screen.session.run.gold = 999
	for shape: String in ["mending", "flaming_blade", "warding"]:
		stage.give("iron_ring", shape)
	stage.give("iron_shield", "mending")
	screen.session.run.bag.add(stage.goods("ruby"), 7)
	for quest in TOWN.quests:
		screen.session.quests.meet(quest)


func _give_match(need: VisitorNeed) -> void:
	for id: String in ["iron_ring", "iron_dagger", "iron_amulet", "iron_shield"]:
		for shape: String in ["mending", "flaming_blade", "warding", "tempering"]:
			var carried := stage.give(id, shape)
			if need.wanted.is_met_by(carried):
				return
			screen.session.run.bag.contents.erase(carried)
	fail_test("nothing single would do for %s" % need.id)


## The button with the picture of the only item for sale
func _item_button(view: StallView) -> Button:
	var icon := screen._stall.stall.wares()[0].goods.icon
	for picture: TextureRect in view.find_children("*", "TextureRect", true, false):
		if picture.texture != icon:
			continue
		var above := picture.get_parent()
		while above != view:
			if above is Button:
				return above
			above = above.get_parent()
	return null


func _drag(from: Vector2, to: Vector2) -> void:
	stage.move_mouse(from)
	stage.mouse_button(MOUSE_BUTTON_LEFT, true)
	for i in 10:
		var motion := InputEventMouseMotion.new()
		motion.position = from.lerp(to, (i + 1) / 10.0)
		motion.global_position = motion.position
		motion.relative = (to - from) / 10.0
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT
		stage.push_input(motion, true)
		await wait_process_frames(1)
	stage._mouse = to
	stage.mouse_button(MOUSE_BUTTON_LEFT, false)
	await wait_process_frames(2)


func _button_with(text: String, view: Node) -> Button:
	for button: Button in view.find_children("*", "Button", true, false):
		if button.text.contains(text) and button.is_visible_in_tree():
			return button
	return null


## Every button and text that can be seen is on the screen, and no text sticks out of its button
func _check_fits(part: Control, what: String) -> void:
	var whole := Rect2(Vector2.ZERO, stage.size).grow(1.0)
	var out: PackedStringArray = []
	for control: Control in part.find_children("*", "Control", true, false):
		if not (control is Button or control is Label) or not control.is_visible_in_tree():
			continue
		if _is_scrolled(control):
			continue
		if not whole.encloses(control.get_global_rect()):
			out.append("%s off the screen at %s" % [control.get("text"), control.get_global_rect()])
		var button := control.get_parent() as Button
		if (
			button != null
			and not button.get_global_rect().grow(1.0).encloses(control.get_global_rect())
		):
			out.append("%s sticks out of its button" % control.get("text"))
	assert_eq(out, PackedStringArray(), what)


func _is_scrolled(control: Control) -> bool:
	var above := control.get_parent()
	while above != null:
		if above is ScrollContainer:
			return true
		above = above.get_parent()
	return false
