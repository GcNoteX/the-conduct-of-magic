class_name Lab
extends Control
## The Lab: the inscribing table on a fixed, limited stock of materials, with every woven item and
## a few practice commissions, to try weaving and inscribing without playing a day. Restock fills
## the materials back up, Deliver hands the open practice item to its customer and shows what
## they'd pay, New customer makes up another job that fits, and Reset starts the Lab over. Nothing
## here is saved.

const MAIN_MENU_SCENE := SaveManager.MAIN_MENU_SCENE
const BAR_HEIGHT := 48.0

@export var setup: LabSetup = preload("res://lab/lab_setup.tres")

var player: Player

var _rng := RandomNumberGenerator.new()

var _money: Label
var _result: Label
var _deliver_button: Button

@onready var table: InscribingTable = $Table/InscribingTable


func _ready() -> void:
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_build_bar()
	reset()


func _process(_delta: float) -> void:
	_refresh_bar()


## Starts the Lab over with the setup's stock, items and practice commissions
func reset() -> void:
	player = setup.create_lab_player()
	PlayerManager.set_player(player)
	table.open(player, setup.shown_materials())
	_result.text = "Lab: try weaving and inscribing. Nothing here is saved."


## A made-up customer brings an item and asks for enchantments that fit on it
func new_customer() -> Commission:
	var c := setup.add_random_job(player, _rng)
	table.resume()
	table.open_item_at(player.items.find(c.item))
	_result.text = (
		"%s brings a %s and asks for %s, for %dg."
		% [
			c.visit.slip.customer_name,
			c.visit.slip.item.display_name.to_lower(),
			c.visit.slip.enchantment_names(),
			c.visit.slip.payment
		]
	)
	return c


func restock() -> void:
	setup.restock(player)
	table.resume()
	_result.text = "Materials filled back up to the starting stock."


## The practice commission for the item open on the table, or null
func open_commission() -> Commission:
	var inst := table.open_item()
	if inst == null:
		return null
	for c in player.commissions:
		if c.item == inst and not c.collected:
			return c
	return null


## Hands the open practice item to its customer; returns what they paid, or -1 when the open
## item isn't a practice commission
func deliver() -> int:
	var c := open_commission()
	if c == null:
		_result.text = 'Only practice commissions can be delivered. Pick an item marked "for".'
		return -1
	var done := c.fulfilled()
	var missing: Array[String] = []
	for i in done.size():
		if not done[i]:
			missing.append(c.visit.slip.enchantments[i].enchantment_name)
	var paid := c.collect(player, 1)
	var who := c.visit.slip.customer_name
	if missing.is_empty():
		_result.text = "%s paid the full %dg. Everything they asked for was there." % [who, paid]
	else:
		_result.text = (
			"%s paid %dg of %dg. Missing: %s."
			% [who, paid, c.visit.slip.payment, ", ".join(missing)]
		)
	table.resume()
	return paid


func _refresh_bar() -> void:
	_money.text = "%dg" % player.money if player else ""
	_deliver_button.disabled = open_commission() == null


func _build_bar() -> void:
	var bar := PanelContainer.new()
	bar.theme_type_variation = UiStyles.BAR_PANEL
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.custom_minimum_size.y = BAR_HEIGHT
	add_child(bar)
	# The bar grows to fit its buttons; the table starts below it so nothing hides under it
	bar.resized.connect(func() -> void: ($Table as Control).offset_top = bar.size.y)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	bar.add_child(row)
	var title := Label.new()
	title.text = "Lab"
	title.theme_type_variation = UiStyles.HEADER_LABEL
	row.add_child(title)
	_money = Label.new()
	_money.theme_type_variation = UiStyles.MONEY_LABEL
	row.add_child(_money)
	_deliver_button = _button(row, "Deliver to the customer", func() -> void: deliver())
	_button(row, "New customer", func() -> void: new_customer())
	_button(row, "Restock materials", restock)
	_button(row, "Reset the Lab", reset)
	_result = Label.new()
	_result.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_result.clip_text = true
	row.add_child(_result)
	_button(row, "Main menu", func() -> void: get_tree().change_scene_to_file(MAIN_MENU_SCENE))


func _button(parent: Control, label: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = label
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(action)
	parent.add_child(b)
	return b
