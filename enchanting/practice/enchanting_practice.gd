class_name EnchantingPractice
extends Control

## A place to try the enchanting on its own, with plenty of reagents and the seven orders from
## the test bench

const MAIN_MENU_SCENE := "res://menus/main_menu.tscn"
const PLENTY := 20

@export var orders: Array[EnchantingWish] = []
@export var reagents: Array[ReagentDefinition] = []

var _screen: EnchantingScreen
var _list: VBoxContainer
var _result: Label
var _current: EnchantingWish
var _designs: Array[EnchantingDesign] = []
var _done: Dictionary[EnchantingWish, bool] = {}


func _ready() -> void:
	theme = CandlelitStyles.THEME
	var backdrop := ColorRect.new()
	backdrop.color = Color("120b1c")
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	_list = VBoxContainer.new()
	_list.custom_minimum_size.x = 820
	centre.add_child(_list)
	_screen = EnchantingScreen.new()
	add_child(_screen)
	_screen.hide()
	_screen.enchanted.connect(_on_enchanted)
	_screen.put_away.connect(_show_list.bind(""))
	_show_list("")


func start(order: EnchantingWish) -> void:
	_current = order
	var stock: Dictionary[ReagentDefinition, int] = {}
	for reagent in reagents:
		stock[reagent] = PLENTY
	var board := EnchantingBoard.new(order.essence, order.wanted)
	_screen.show()
	_screen.open(
		order.essence.display_name, "To make: %s." % order.describe(), board, stock, _designs
	)


## Esc leaves the list. While an item is open, the enchanting screen hears it first.
func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel") and not _screen.visible:
		get_viewport().set_input_as_handled()
		_leave()


func _leave() -> void:
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)


func _on_enchanted(design: EnchantingDesign) -> void:
	if not _designs.any(func(d: EnchantingDesign) -> bool: return d.same_result(design)):
		_designs.append(design)
	var problem := _current.problem_with(design)
	if problem.is_empty():
		_done[_current] = true
		_show_list("That’s what was asked for.")
	else:
		_show_list("Not quite. %s" % problem)


func _show_list(news: String) -> void:
	_screen.hide()
	for child in _list.get_children():
		child.queue_free()
	var title := Label.new()
	title.text = "Enchanting practice"
	title.theme_type_variation = CandlelitStyles.TITLE_LABEL
	_list.add_child(title)
	_result = Label.new()
	_result.text = news if news else "Reagents are free here. Pick something to make."
	_list.add_child(_result)
	for order in orders:
		_add_button(_title_of(order) + ("  (done)" if _done.has(order) else ""), start.bind(order))
	var back := _add_button("Back to the main menu", _leave)
	back.theme_type_variation = CandlelitStyles.LEAVE_BUTTON


func _add_button(text: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = 60
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	_list.add_child(button)
	return button


func _title_of(order: EnchantingWish) -> String:
	return "%s: %s" % [order.essence.display_name, order.describe()]
