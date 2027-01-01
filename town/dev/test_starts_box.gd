class_name TestStartsBox
extends PanelContainer

## Only in debug builds, under the list of runs: buttons that open a prepared start (see
## TownStart) in a run of its own, and one that keeps the run being played as another start.

const FOLDER := "res://town/dev/starts"
const TITLE := "For testing"
const ABOUT := "These open in a run called “%s”. They aren’t in the finished game."
const KEEP := "Keep this run as a start"
const KEPT := "Kept as %s."
const SLOT_NAME := "Test run"

var _slots: TownSlots
var _keeper: TownKeeper
var _town: TownDefinition
## Goes to the town
var _go: Callable
var _status: Label


func _init(slots: TownSlots, keeper: TownKeeper, town: TownDefinition, go: Callable) -> void:
	_slots = slots
	_keeper = keeper
	_town = town
	_go = go


func _ready() -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	CandlelitStyles.add_label(box, TITLE, CandlelitStyles.HEADING_LABEL)
	_status = CandlelitStyles.add_text(box, ABOUT % SLOT_NAME, CandlelitStyles.SOFT_LABEL)
	var row := HFlowContainer.new()
	box.add_child(row)
	for file in ResourceLoader.list_directory(FOLDER):
		_add_start(row, FOLDER.path_join(file))
	if _keeper != null:
		CandlelitStyles.add_button(row, KEEP, _keep)


## Puts a run in the slot for testing and sets it to open next
static func prepare(run: TownRun, slots: TownSlots) -> Error:
	var slot := slots.find(TownSlots.TEST_ID)
	slot.name = SLOT_NAME
	var err := slot.write(TownSaveFile.for_run(run), TownSlot.Kind.HAND)
	if err == OK:
		TownKeeper.open_next(slot, TownSaveFile.open(slot.path_of(TownSlot.Kind.HAND)))
	return err


func _add_start(row: Control, path: String) -> void:
	var run: TownRun = null
	var title := path.get_file().get_basename().capitalize()
	if path.ends_with(".json"):
		var file := TownSaveFile.open(path)
		run = file.to_run(_town) if file != null else null
	elif path.ends_with(".tres"):
		var start := load(path) as TownStart
		if start != null:
			title = start.title
			run = start.to_run(_town)
	if run != null:
		CandlelitStyles.add_button(row, title, _open.bind(run))


func _open(run: TownRun) -> void:
	if prepare(run, _slots) == OK:
		_go.call()
	else:
		_status.text = TownKeeper.FAILED


func _keep() -> void:
	var path := "%s/%s.json" % [FOLDER, _keeper.slot.name.validate_filename().to_snake_case()]
	var text := TownSaveFile.for_run(_keeper.session.run).as_text()
	var err := SaveStore.write_text(path, text, TownSaveFile.is_whole, 0)
	_status.text = KEPT % path if err == OK else TownKeeper.FAILED
