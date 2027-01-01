extends GutTest

## What can be heard in the town prototype, and when

const TOWN := preload("res://town/content/town.tres")
const SCENE := preload("res://town/town.tscn")
const PLACES := "res://town/content/ambience/%s.tres"

var _screen: TownScreen


func before_each() -> void:
	_screen = SCENE.instantiate()
	_screen.saves_progress = false
	add_child_autofree(_screen)
	_screen._close_panel()
	_wait_out()


func test_steps_follow_the_distance_and_the_ground() -> void:
	var run := _screen.session.run
	var steps := _walk(Vector2(850, 885), Vector2(560, 1240))
	assert_between(steps, 6, 10, "about one step every 58 map units of road")
	assert_eq(_ground(Vector2(850, 850)), "step_dirt")
	assert_eq(_ground(Vector2(620, 900)), "step_stone")
	assert_eq(_ground(Vector2(1110, 1332)), "step_water")
	assert_eq(_ground(Vector2(1750, 1400)), "step_leaves")
	assert_eq(_ground(Vector2(300, 900)), "step_grass")
	assert_ne(_ground(Vector2(1300, 1078)), "step_wood")
	run.finished.append(&"bridge")
	assert_eq(_ground(Vector2(1300, 1078)), "step_wood")


func test_standing_still_and_being_moved_make_no_steps() -> void:
	var footsteps := _screen._sounds._footsteps
	_screen.session.run.position = TOWN.stalls[0].position
	for i in 30:
		footsteps._process(0.1)
	assert_eq(_steps_playing(), 0)


func test_buying_and_throwing_away() -> void:
	var session := _screen.session
	var market := TOWN.places[0]
	session.run.position = market.position
	session.buy(market, 0)
	assert_true(_heard(Sounds.COINS_PAID))
	assert_true(_heard(Sounds.GOODS))
	_wait_out()
	session.throw_away(session.run.bag.contents[0])
	assert_true(_heard(Sounds.GOODS))
	assert_false(_heard(Sounds.COINS_PAID))
	_wait_out()
	session.advance(10.0)
	assert_false(SoundPlayer.has_just_played(), "time passing is silent")


func test_a_quest_sounds_once() -> void:
	var quest := TOWN.quests[0]
	var choice := quest.steps[0].choices[0]
	_screen.session.quests.meet(quest)
	_screen.session.run.bag.add(choice.wanted.goods, choice.wanted.count)
	_screen.session.changed.emit()
	_wait_out()
	_screen.session.quests.choose(quest, choice)
	assert_true(_heard(Sounds.QUEST_DONE))
	for other: SoundEffect in [Sounds.GOODS, Sounds.SOMETHING_LEARNED, Sounds.COINS_PAID]:
		assert_false(_heard(other))


func test_panels_open_and_close_with_one_sound_each() -> void:
	_screen._use(TOWN.places[0])
	await wait_process_frames(1)
	assert_gt(SoundPlayer.count_of(Sounds.PANEL_OPEN), 0)
	_screen._open(_screen._notice)
	await wait_process_frames(2)
	assert_eq(_screen._sounds._open_panel, _screen._notice)
	_screen._close_panel()
	await wait_process_frames(2)
	assert_null(_screen._sounds._open_panel)
	assert_gt(SoundPlayer.count_of(Sounds.PANEL_CLOSE), 0)


func test_a_stall_visitor_is_announced() -> void:
	_screen.session.run.position = TOWN.stalls[0].position
	_screen._use(TOWN.stalls[0])
	await wait_process_frames(2)
	assert_gt(SoundPlayer.count_of(Sounds.STALL_SET_UP), 0)
	var stall := _screen._stall.stall
	stall.wait()
	_wait_out()
	while stall.phase == StallSession.Phase.WAITING:
		stall.pass_time(5.0)
	assert_true(_heard(Sounds.VISITOR_ARRIVES))


func test_places_sound_different_by_day_and_night() -> void:
	var market: AmbienceLayer = load(PLACES % "market")
	var river: AmbienceLayer = load(PLACES % "river")
	var birds: AmbienceLayer = load(PLACES % "birds")
	var crickets: AmbienceLayer = load(PLACES % "crickets")
	var stall := TOWN.stalls[0].position
	assert_almost_eq(market.level_at(stall, 0.0), 1.0, 0.01)
	assert_eq(market.level_at(stall, 1.0), 0.0, "nobody is at the market at night")
	assert_eq(market.level_at(Vector2(255, 295), 0.0), 0.0)
	assert_eq(river.level_at(stall, 0.0), 0.0)
	assert_almost_eq(river.level_at(Vector2(1110, 1332), 1.0), 1.0, 0.01)
	assert_eq([birds.level_at(stall, 0.0), crickets.level_at(stall, 0.0)], [1.0, 0.0])
	assert_eq([birds.level_at(stall, 1.0), crickets.level_at(stall, 1.0)], [0.0, 1.0])


func test_places_fade_into_each_other() -> void:
	var ambience := _screen._sounds._ambience
	ambience.fade_seconds = 1.0
	_listen(ambience, Vector2(300, 900), 0.0, 1.5)
	var birds: AmbienceLayer = load(PLACES % "birds")
	var crickets: AmbienceLayer = load(PLACES % "crickets")
	assert_almost_eq(ambience.level_of(birds), 1.0, 0.01)
	_listen(ambience, Vector2(300, 900), 1.0, 0.5)
	assert_between(ambience.level_of(birds), 0.3, 0.7)
	assert_between(ambience.level_of(crickets), 0.3, 0.7)
	_listen(ambience, Vector2(300, 900), 1.0, 1.0)
	assert_eq(ambience.level_of(birds), 0.0)
	assert_false(ambience._voices[birds].playing, "a silent one takes no work")
	for layer: AmbienceLayer in _screen._sounds.places:
		assert_true((layer.stream as AudioStreamOggVorbis).loop)


func test_drawing_rises_up_the_scale_and_undoing_goes_back() -> void:
	var iron: EssenceDefinition
	var run := _screen.session.run
	for place in TOWN.places:
		for line in place.stock:
			if line.goods.essence != null and iron == null:
				iron = line.goods.essence
	var board := EnchantingBoard.new(iron, run.shapes.duplicate())
	var sounds := EnchantingSounds.new()
	add_child_autofree(sounds)
	sounds.watch(board)
	board.insert(load("res://town/content/goods/ruby.tres").reagent)
	assert_true(_heard(Sounds.REAGENT_IN))
	var ends := Binding.thread_ends(board.binding.all_threads()[0])
	_wait_out()
	board.draw_thread(ends[0], ends[1])
	assert_true(_heard(Sounds.THREAD_DRAWN))
	assert_eq(SoundPlayer._last_take[Sounds.THREAD_DRAWN], 0)
	_wait_out()
	board.erase_thread(Binding.thread(ends[0], ends[1]))
	assert_true(_heard(Sounds.THREAD_UNDONE))
	_wait_out()
	board.take_out(0)
	assert_true(_heard(Sounds.REAGENT_OUT))


func test_a_finished_item_is_heard() -> void:
	var enchanting := EnchantingScreen.new()
	add_child_autofree(enchanting)
	enchanting.enchanted.emit(null)
	assert_true(_heard(Sounds.ITEM_ENCHANTED))


func _ground(point: Vector2) -> String:
	var run := _screen.session.run
	return TOWN.terrain.footsteps_at(point, run.finished).resource_path.get_file().get_basename()


## Walks a route with the sounds running, and counts the steps
func _walk(from: Vector2, to: Vector2) -> int:
	var session := _screen.session
	session.run.position = from
	var footsteps := _screen._sounds._footsteps
	footsteps.show_session(session)
	session.travel.start_walking(session.travel.plan_route(to))
	var steps := 0
	while session.travel.is_walking():
		SoundPlayer._process(0.02)
		_screen._process(0.02)
		footsteps._process(0.02)
		if _steps_playing() > 0:
			steps += 1
	return steps


## Steps that start at this moment
func _steps_playing() -> int:
	return (
		SoundPlayer
		. _last_played
		. keys()
		. filter(
			func(e: SoundEffect) -> bool: return e.resource_path.contains("step_") and _heard(e)
		)
		. size()
	)


func _listen(ambience: AmbiencePlayer, at: Vector2, darkness: float, seconds: float) -> void:
	for i in roundi(seconds / 0.02):
		ambience.listen(at, darkness)
		for layer in ambience.layers:
			ambience._voices[layer]._process(0.02)


func _heard(effect: SoundEffect) -> bool:
	return SoundPlayer._last_played.get(effect, -1.0) == SoundPlayer._now


## Lets every sound be heard again
func _wait_out() -> void:
	SoundPlayer._process(3.0)
