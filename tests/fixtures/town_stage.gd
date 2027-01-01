class_name TownStage
extends SubViewport

## The town's screen on a stage of its own for tests, so simulated mouse and keys reach it and
## nothing else. It takes care of leaving the player's settings as they were.

const SCENE := preload("res://town/town.tscn")
const SETTINGS_FILE := "user://test_town_settings.cfg"

var screen: TownScreen
var _mouse := Vector2.ZERO


static func create(test: GutTest, stage_size: Vector2i = Vector2i(1920, 1080)) -> TownStage:
	var out := TownStage.new()
	out.size = stage_size
	Settings.save_path = SETTINGS_FILE
	test.add_child_autofree(out)
	out.screen = SCENE.instantiate()
	out.screen.saves_progress = false
	out.add_child(out.screen)
	out.screen._close_panel()
	return out


## Starts with nothing changed from how the game comes
static func use_default_settings() -> void:
	Settings.save_path = SETTINGS_FILE
	Settings.interface.read(ConfigFile.new())
	Settings.interface.changed.emit()
	Settings.set_text_scale(1.0)
	# The first-time guide would be over whatever is being looked at
	EnchantingOptions.set_guide_seen(true)


## Puts the settings back as the player has them
static func restore_settings() -> void:
	DirAccess.remove_absolute(SETTINGS_FILE)
	Settings.save_path = Settings.SAVE_PATH
	Settings.load_settings()
	Settings.interface.changed.emit()


func press_key(key: Key) -> void:
	hold_key(key, true)
	hold_key(key, false)


func hold_key(key: Key, is_down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = is_down
	push_input(event, true)


func move_mouse(to: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = to
	event.global_position = to
	event.relative = to - _mouse
	event.button_mask = Input.get_mouse_button_mask()
	_mouse = to
	push_input(event, true)


func mouse_button(button: MouseButton, is_down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = is_down
	event.position = _mouse
	event.global_position = _mouse
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if is_down else 0 as MouseButtonMask
	push_input(event, true)


func click(at: Vector2) -> void:
	move_mouse(at)
	mouse_button(MOUSE_BUTTON_LEFT, true)
	mouse_button(MOUSE_BUTTON_LEFT, false)


func wheel(steps: int) -> void:
	var button := MOUSE_BUTTON_WHEEL_DOWN if steps > 0 else MOUSE_BUTTON_WHEEL_UP
	for i in absi(steps):
		mouse_button(button, true)
		mouse_button(button, false)


## Waits until buttons that have just appeared work. In real time, as that is what they go by.
func outlast_guards() -> void:
	var made_at := Time.get_ticks_msec()
	while Time.get_ticks_msec() - made_at < PressGuard.SECONDS * 1100.0:
		await get_tree().process_frame


## A visible button with this text in a part of the screen, or null
func button(text: String, part: Node = null) -> Button:
	for found: Button in (part if part != null else screen).find_children(
		"*", "Button", true, false
	):
		if found.text == text and found.is_visible_in_tree():
			return found
	return null


## Everything written that can be seen in a part of the screen
func texts(part: Node) -> PackedStringArray:
	var out: PackedStringArray = []
	for label: Label in part.find_children("*", "Label", true, false):
		if label.is_visible_in_tree():
			out.append(label.text)
	return out


func place(id: StringName) -> PlaceDefinition:
	for found in screen.town.places:
		if found.id == id:
			return found
	return null


func goods(id: String) -> GoodsDefinition:
	return load("res://town/content/goods/%s.tres" % id)


## Puts an enchanted item in the bag
func give(id: String, shape: String) -> CarriedGoods:
	var out := CarriedGoods.create(goods(id))
	out.design = EnchantingDesign.new()
	out.design.essence = out.goods.essence
	var placed := PlacedEnchantment.new()
	placed.shape = load("res://enchanting/content/enchantments/%s.tres" % shape)
	out.design.placed.append(placed)
	screen.session.run.bag.contents.append(out)
	screen.session.changed.emit()
	return out


## Stands the player at a spot and uses it
func use(spot: MapSpot) -> void:
	screen.session.run.position = spot.position
	screen._map.show_session(screen.session)
	screen._on_picked_thing(spot)


## Sets up a stall with somebody there who wants `need`
func open_stall(need: VisitorNeed) -> StallSession:
	var spot := screen.town.stalls[0]
	use(spot)
	var stall := screen._stall.stall
	stall.phase = StallSession.Phase.TALKING
	stall.visitor = need
	stall.speech = need.words
	stall.tries_left = StallSession.TRIES
	stall.changed.emit()
	return stall
