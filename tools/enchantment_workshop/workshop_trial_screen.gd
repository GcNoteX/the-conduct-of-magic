class_name WorkshopTrialScreen
extends Control

## Opens the game's own enchanting screen on a trial from the workshop, with as many reagents as
## you like. Run on its own, it reads the trial the workshop wrote down last.

signal closed

const PLENTY := 99
## How far across the screen the news stands
const NEWS_AT := 0.27

## Set before it is added to the tree when the workshop shows it itself
var trial: WorkshopTrial

var _screen: EnchantingScreen
var _news: PanelContainer
var _news_text: Label
var _designs: Array[EnchantingDesign] = []
var _is_alone := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if trial == null and ResourceLoader.exists(WorkshopTrial.FILE):
		_is_alone = true
		trial = ResourceLoader.load(WorkshopTrial.FILE, "", ResourceLoader.CACHE_MODE_IGNORE)
	_screen = EnchantingScreen.new()
	add_child(_screen)
	_screen.enchanted.connect(_on_enchanted)
	_screen.put_away.connect(_on_put_away)
	_news = PanelContainer.new()
	_news.theme = CandlelitStyles.THEME
	_news.modulate.a = 0.0
	add_child(_news)
	_news_text = CandlelitStyles.add_label(_news, "", CandlelitStyles.HEADING_LABEL)
	_news.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	# Over the board, clear of the item's name
	_news.anchor_left = NEWS_AT
	_news.anchor_right = NEWS_AT
	_news.offset_top = 48.0
	_news.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_news.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if trial != null:
		_open()


func _open() -> void:
	var stock: Dictionary[ReagentDefinition, int] = {}
	for reagent in trial.reagents:
		stock[reagent] = PLENTY
	var board := EnchantingBoard.new(trial.essence, trial.shapes)
	_screen.open(trial.title, "Trying things out. Reagents never run out.", board, stock, _designs)


func _on_enchanted(design: EnchantingDesign) -> void:
	if not _designs.any(func(d: EnchantingDesign) -> bool: return d.same_result(design)):
		_designs.append(design)
	var names: PackedStringArray = []
	for shape in design.shapes():
		names.append(shape.display_name)
	for t in design.traits:
		names.append(t.display_name)
	_open()
	_news_text.text = "Made: %s" % ", ".join(names)
	_news.modulate.a = 1.0
	create_tween().tween_property(_news, "modulate:a", 0.0, 1.0).set_delay(3.0)


func _on_put_away() -> void:
	if _is_alone:
		get_tree().quit()
	else:
		closed.emit()
