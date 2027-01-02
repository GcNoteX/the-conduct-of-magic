extends GutTest

## The town prototype's screen: the map, the sidebar and the small buttons

const TOWN := preload("res://town/content/town.tres")
const SCENE := preload("res://town/town.tscn")


func test_the_sidebar_gives_its_space_to_the_map() -> void:
	var screen := _open_screen()
	assert_false(screen.is_sidebar_open())
	var wide := screen._map.size.x
	screen._sidebar_out = 1.0
	assert_true(screen.is_sidebar_open())
	assert_almost_eq(screen._map.size.x, wide - TownScreen.SIDEBAR_WIDTH, 1.0)


func test_the_map_shows_no_edges_and_points_match() -> void:
	var screen := _open_screen()
	var map := screen._map
	for by: Vector2 in [Vector2.ZERO, Vector2(9999, 9999), Vector2(-9999, -9999)]:
		map.pan(by)
		assert_true(map._map_rect().grow(0.5).encloses(Rect2(Vector2.ZERO, map.size)))
		var point := map.map_point(map.global_position + Vector2(200, 300))
		assert_almost_eq(map.to_screen(point), Vector2(200, 300), Vector2(0.1, 0.1))


func test_the_whole_map_leaves_out_the_people() -> void:
	var screen := _open_screen()
	var map := screen._map
	var quest := TOWN.quests[0]
	assert_eq(map.thing_at(quest.position), quest)
	screen._show_whole(true)
	map._out = 1.0
	assert_ne(map.thing_at(quest.position), quest)
	var market := _place(&"market")
	assert_eq(map.thing_at(market.position), market)
	assert_true(Rect2(Vector2.ZERO, map.size).encloses(map._map_rect()))
	screen._on_picked_ground(market.position)
	assert_false(map.shows_whole, "setting off goes back up close")


func test_arriving_opens_nothing_until_clicked() -> void:
	var screen := _open_screen()
	var market := _place(&"market")
	screen._on_picked_thing(market)
	assert_true(screen.session.travel.is_walking())
	for i in 100:
		if screen.session.travel.is_walking():
			screen._process(0.1)
	assert_true(screen.session.is_at(market.position))
	assert_null(screen._open_panel)
	screen._on_picked_thing(market)
	assert_eq(screen._open_panel, screen._place_panel)
	assert_eq(screen._place_panel.place, market)


func test_stopping_beside_someone_does_not_move_the_player() -> void:
	var screen := _open_screen()
	var bridge := TOWN.quests[0]
	for side: Vector2 in [Vector2.LEFT, Vector2.DOWN]:
		var from := bridge.position + side * 120.0
		if not screen.session.travel.can_reach(from):
			continue
		screen.session.run.position = from
		screen._map.show_session(screen.session)
		screen._on_picked_thing(bridge)
		var before := screen._map._player_at
		var largest := 0.0
		for i in 400:
			if screen.session.travel.is_walking():
				screen._process(0.02)
			screen._map._process(0.02)
			largest = maxf(largest, screen._map._player_at.distance_to(before))
			before = screen._map._player_at
		assert_lt(largest, 4.0, "no jump along the way or on arriving")
		assert_almost_eq(before, screen.session.run.position, Vector2.ONE)
		assert_true(screen.session.is_at(bridge.position))
		var stood := before - bridge.position
		assert_almost_eq(stood.length(), TownSession.BESIDE, 1.0)
		assert_almost_eq(screen._map._looking_at, before, Vector2.ONE)


func test_dragging_the_map_stops_following_until_the_next_walk() -> void:
	var screen := _open_screen()
	var map := screen._map
	map.pan(Vector2(-200, 0))
	var looked := map._looking_at
	map._process(0.5)
	assert_eq(map._looking_at, looked)
	screen._on_picked_thing(_place(&"market"))
	map._process(0.5)
	assert_ne(map._looking_at, looked)


func test_talking_shows_what_came_of_it() -> void:
	var screen := _open_screen()
	var bridge := TOWN.quests[0]
	screen.session.run.position = bridge.position
	var choice := bridge.steps[0].choices[0]
	screen.session.run.bag.add(choice.wanted.goods, choice.wanted.count)
	screen._on_picked_thing(bridge)
	assert_eq(screen._open_panel, screen._quest_panel)
	assert_true(screen.session.quests.has_met(bridge))
	screen._quest_panel._choose(choice)
	assert_true(screen.session.quests.is_done(bridge))
	await wait_process_frames(2)
	assert_has(_texts(screen._quest_panel.content), choice.news)
	screen._on_story_wanted(bridge)
	assert_eq(screen._open_panel, screen._notice)


func test_a_stall_is_set_up_and_packed_up() -> void:
	var screen := _open_screen()
	var spot := TOWN.stalls[0]
	screen.session.run.position = spot.position
	screen._on_picked_thing(spot)
	assert_true(screen._stall.visible)
	assert_false(screen._cursor.enabled)
	var stall := screen._stall.stall
	stall.wait()
	while stall.phase == StallSession.Phase.WAITING:
		screen._stall._process(0.1)
	assert_has(_texts(screen._stall._words), "“%s”" % stall.visitor.words)
	assert_eq(screen._stall._figure.texture, stall.visitor.person.figure)
	screen._on_packed_up()
	assert_false(screen._stall.visible)
	assert_true(screen._cursor.enabled)


func test_the_grid_stays_as_it_was_set() -> void:
	var screen := _open_screen()
	assert_false(screen._map.shows_grid)
	screen._on_grid_toggled()
	screen._on_picked_ground(_place(&"market").position)
	assert_true(screen._map.shows_grid)
	screen._on_stopped()
	assert_true(screen._map.shows_grid)


func test_music_goes_on_to_the_next_song() -> void:
	var screen := _open_screen()
	var music := screen._music
	music.set_on(true)
	assert_eq(music.tracks.size(), 5)
	for track in music.tracks:
		assert_not_null(track.stream, track.title)
		assert_false(track.author.is_empty(), track.title)
	music.silence_seconds = 0.0
	var first := music.current()
	music._player.finished.emit()
	await wait_seconds(0.2)
	assert_ne(music.current(), first)
	assert_eq(music._player.current_stream(), music.current().stream)
	music.set_on(false)
	assert_null(music._player.current_stream())


func _open_screen() -> TownScreen:
	var screen: TownScreen = SCENE.instantiate()
	screen.saves_progress = false
	add_child_autofree(screen)
	screen._close_panel()
	return screen


## Everything written in a part of the screen
func _texts(parent: Node) -> Array[String]:
	var out: Array[String] = []
	for label: Label in parent.find_children("*", "Label", true, false):
		out.append(label.text)
	return out


func _place(id: StringName) -> PlaceDefinition:
	for place in TOWN.places:
		if place.id == id:
			return place
	return null
