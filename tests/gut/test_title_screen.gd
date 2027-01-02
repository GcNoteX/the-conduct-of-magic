extends GutTest

## The title screen: its pictures, switching between them, and where the menu goes

var _title_before: InterfacePreferences.Title
var _scale_before := 1.0


func before_each() -> void:
	_title_before = Settings.interface.title
	_scale_before = Settings.get_text_scale()


func after_each() -> void:
	Settings.interface.title = _title_before
	Settings.set_text_scale(_scale_before)


func test_every_picture_is_whole() -> void:
	for title: int in InterfacePreferences.Title.size():
		var picture := MainMenu.PICTURES[title as InterfacePreferences.Title]
		assert_eq(picture.back.get_size(), TitlePicture.SIZE)
		assert_true(Rect2(Vector2.ZERO, TitlePicture.SIZE).encloses(picture.menu_area))
		for layer in picture.layers:
			assert_not_null(layer.texture)


func test_f2_goes_through_the_pictures() -> void:
	var menu := _open()
	Settings.interface.title = InterfacePreferences.Title.STALL
	var key := InputEventKey.new()
	key.keycode = KEY_F2
	key.pressed = true
	var seen: Array[TitlePicture] = []
	for i in InterfacePreferences.Title.size():
		seen.append(menu._backdrop.picture)
		menu._unhandled_key_input(key)
	assert_eq(seen, Array(MainMenu.PICTURES.values(), TYPE_OBJECT, &"Resource", TitlePicture))
	assert_eq(menu._backdrop.picture, seen[0], "and around again")


func test_the_menu_stays_on_the_screen_with_the_largest_text() -> void:
	Settings.set_text_scale(Settings.TEXT_SCALES.back())
	var menu := _open()
	menu._continue_button.show()
	menu._save_label.text = "Day 12, 340 gold"
	menu._save_label.show()
	for title: int in InterfacePreferences.Title.size():
		Settings.interface.title = title as InterfacePreferences.Title
		menu._lay_out()
		assert_true(menu.get_rect().encloses(menu._menu.get_rect()), "picture %d" % title)


func test_the_menu_takes_on_the_look_of_its_picture() -> void:
	var menu := _open()
	Settings.interface.title = InterfacePreferences.Title.ROAD
	menu._show_picture()
	var board := MainMenu.PICTURES[InterfacePreferences.Title.ROAD].menu_theme
	assert_eq(
		menu._settings_button.get_theme_stylebox(&"normal"),
		board.get_stylebox(&"normal", &"Button")
	)
	Settings.interface.title = InterfacePreferences.Title.TOWN
	menu._show_picture()
	assert_ne(
		menu._settings_button.get_theme_stylebox(&"normal"),
		board.get_stylebox(&"normal", &"Button")
	)


func test_things_move_but_never_vanish_for_good() -> void:
	for motion: int in TitleLayer.Motion.size():
		var most := 0.0
		for step in 200:
			var now := step * 0.1
			var kind := motion as TitleLayer.Motion
			most = maxf(most, TitleBackdrop.strength_of(kind, now))
			assert_lt(TitleBackdrop.offset_of(kind, now).length(), 20.0)
		assert_gt(most, 0.9)


func _open() -> MainMenu:
	var menu := MainMenu.new()
	add_child_autofree(menu)
	return menu
