@tool
class_name InterfacePreferences
extends RefCounted

## How the player likes the town's screen laid out and controlled. Settings owns one and keeps it
## in its file: every property listed in SAVED is saved under its own name.

## Something was changed while playing, and not while reading the file
signal changed

## Ways to lay out the time, gold, energy, bag and quests
enum Hud { SIDEBAR, BAR, KEEPSAKES }
## Ways to talk and offer things at a stall
enum Stall { CARD, BUBBLE, SHELF }
## Pictures for the title screen
enum Title { STALL, BENCH, TOWN, ROAD }
enum BagOrder { PACKED, KIND, WORTH }
enum BagFilter { ALL, PLAIN, ENCHANTED, MATERIALS }

const SECTION := "interface"
const SAVED: Array[StringName] = [
	&"title",
	&"hud",
	&"stall",
	&"walks_with_keys",
	&"pans_at_edges",
	&"hurries",
	&"eases_panels",
	&"remembers_open",
	&"open_part",
	&"shows_grid",
	&"zoomed_out",
	&"bag_order",
	&"bag_filter",
	&"buy_count",
	&"knows_hurrying",
]

var title := Title.STALL:
	set(value):
		title = value
		_notify()
var hud := Hud.SIDEBAR:
	set(value):
		hud = value
		_notify()
var stall := Stall.CARD:
	set(value):
		stall = value
		_notify()
## Whether the arrow keys walk instead of moving the map
var walks_with_keys := false:
	set(value):
		walks_with_keys = value
		_notify()
## Whether the map moves while the mouse is at the edge of the screen
var pans_at_edges := false:
	set(value):
		pans_at_edges = value
		_notify()
## Whether walks are always shown sped up, and not only while Shift is held
var hurries := false:
	set(value):
		hurries = value
		_notify()
## Whether panels slide and numbers count, instead of changing at once
var eases_panels := true:
	set(value):
		eases_panels = value
		_notify()
## Whether the town opens with the drawer, grid and zoom it was left with
var remembers_open := true:
	set(value):
		remembers_open = value
		_notify()
## The part of the HUD that was open (see HudView.Part)
var open_part := 0:
	set(value):
		open_part = value
		_notify()
var shows_grid := false:
	set(value):
		shows_grid = value
		_notify()
## How far out the map was, from 0 up close to just under 1
var zoomed_out := 0.0:
	set(value):
		zoomed_out = value
		_notify()
var bag_order := BagOrder.PACKED:
	set(value):
		bag_order = value
		_notify()
var bag_filter := BagFilter.ALL:
	set(value):
		bag_filter = value
		_notify()
## How many things one press buys (see Shopping.COUNTS)
var buy_count := 1:
	set(value):
		buy_count = value
		_notify()
## Whether the player has been told about hurrying
var knows_hurrying := false:
	set(value):
		knows_hurrying = value
		_notify()

var _is_reading := false


## Takes what is in the settings file. Anything missing or of the wrong type gets its default.
func read(config: ConfigFile) -> void:
	_is_reading = true
	var defaults := InterfacePreferences.new()
	for key in SAVED:
		var value: Variant = config.get_value(SECTION, key, defaults.get(key))
		set(key, value if typeof(value) == typeof(defaults.get(key)) else defaults.get(key))
	title = clampi(title, 0, Title.size() - 1) as Title
	hud = clampi(hud, 0, Hud.size() - 1) as Hud
	stall = clampi(stall, 0, Stall.size() - 1) as Stall
	bag_order = clampi(bag_order, 0, BagOrder.size() - 1) as BagOrder
	bag_filter = clampi(bag_filter, 0, BagFilter.size() - 1) as BagFilter
	_is_reading = false


func write(config: ConfigFile) -> void:
	for key in SAVED:
		config.set_value(SECTION, key, get(key))


## Goes to the next layout, or back with a `step` of -1
func cycle_hud(step: int = 1) -> void:
	hud = posmod(hud + step, Hud.size()) as Hud


func cycle_title(step: int = 1) -> void:
	title = posmod(title + step, Title.size()) as Title


func cycle_stall(step: int = 1) -> void:
	stall = posmod(stall + step, Stall.size()) as Stall


func _notify() -> void:
	if not _is_reading:
		changed.emit()
