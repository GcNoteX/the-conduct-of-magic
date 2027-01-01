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
	var request := screen.session.run.requests[0]
	assert_eq(map.thing_at(request.definition.position), request)
	screen._show_whole(true)
	map._out = 1.0
	assert_ne(map.thing_at(request.definition.position), request)
	var market := _place(&"market")
	assert_eq(map.thing_at(market.position), market)
	assert_true(Rect2(Vector2.ZERO, map.size).encloses(map._map_rect()))
	screen._walk_to(market.position)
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


func test_the_grid_stays_as_it_was_set() -> void:
	var screen := _open_screen()
	assert_false(screen._map.shows_grid)
	screen._on_grid_toggled()
	screen._walk_to(_place(&"market").position)
	assert_true(screen._map.shows_grid)
	screen._on_stopped()
	assert_true(screen._map.shows_grid)


func test_music_goes_on_to_the_next_song() -> void:
	var screen := _open_screen()
	var music := screen._music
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


func _place(id: StringName) -> PlaceDefinition:
	for place in TOWN.places:
		if place.id == id:
			return place
	return null
