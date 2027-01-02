class_name TownKeeper
extends Node

## Keeps the run being played safe: it knows which slot the run is in, autosaves at quiet moments,
## saves when the window is closed, and remembers which run to open when the town opens next.

## Autosaved, or not: `problem` is empty if it went well
signal autosaved(problem: String)

const TOWN_SCENE := "res://town/town.tscn"
## Something worth saving has happened and time goes on: seconds between two autosaves
const SOONEST := 8.0
## Seconds of play after which it saves even if nothing special happened
const LONGEST := 180.0
const FAILED := "Couldn’t save. Your last save is still safe."
const CLOSE_TITLE := "Couldn’t save"
const CLOSE_WORDS := "The game couldn’t save. If you leave, you lose what you did since %s."
const WAS_DAMAGED := "The last save was damaged, so this is the one before it."
const ALL_DAMAGED := "A save here is damaged and couldn’t be opened. The file is still there."
## Fields that change without the player doing anything
const NO_NEWS: Array[String] = ["seconds_played"]

## What was picked to open when the town opens next. The save is held here and not looked up
## again: saving the run being left can move or replace its file.
static var _next_file: TownSaveFile
static var _next_slot := ""
## Whether anything was picked. Without a file, that means a new run.
static var _has_next := false

var slots: TownSlots
var slot: TownSlot
var session: TownSession
## What opening the run changed, to tell the player
var notes: PackedStringArray = []
## Whether the player picked this run from a list, and doesn't have to be asked again
var was_picked := false
## Off in tests, so they don't touch the player's saves
var is_on := true
## Closes the game once it's saved
var quit: Callable

var _is_wanted := false
var _since_save := 0.0
## The run as it was last saved or opened
var _saved_state := 0
## The run as it was last saved by hand, so saving twice doesn't push out an older save
var _hand_state := 0
var _closing: ConfirmationDialog


func _init(new_slots: TownSlots = null) -> void:
	slots = new_slots


func _ready() -> void:
	if not quit.is_valid():
		quit = get_tree().quit


func _exit_tree() -> void:
	if is_on:
		get_tree().auto_accept_quit = true


## Opens a save when the town opens next
static func open_next(from: TownSlot, file: TownSaveFile) -> void:
	_has_next = true
	_next_slot = from.id
	_next_file = file


## When nothing is opened after all
static func forget_next() -> void:
	_has_next = false
	_next_file = null


static func start_new_next() -> void:
	_has_next = true
	_next_file = null


## Starts looking after saves, and returns the run to play, or null for a new one
func take_run(town: TownDefinition) -> TownRun:
	get_tree().auto_accept_quit = false
	if slots == null:
		slots = TownSlots.new()
	var file := _next_file
	was_picked = _has_next
	_next_file = null
	_has_next = false
	if file != null:
		slot = slots.find(_next_slot)
	elif not was_picked:
		var found := slots.all()
		if not found.is_empty():
			slot = found[0]
			file = slot.newest()
			if slot.is_recovered:
				notes.append(WAS_DAMAGED)
		elif slots.count_broken() > 0:
			notes.append(ALL_DAMAGED)
	var run := file.to_run(town) if file != null else null
	if file != null:
		notes.append_array(file.notes)
	if run == null:
		slot = slots.make_new()
		return null
	_keep_what_is_ahead(file)
	if file.version < TownSaveSteps.VERSION or not file.notes.is_empty():
		slot.keep_as_it_was(file)
	return run


## Follows a run that is played from now on
func follow(new_session: TownSession) -> void:
	session = new_session
	session.quests.moved_on.connect(ask_to_save.unbind(2))
	_since_save = 0.0
	_is_wanted = false
	_saved_state = _state_of(TownSaveFile.for_run(session.run))
	_hand_state = 0


## Gives a run that starts from day 1 a place of its own, once the one played before is saved
func begin_new() -> Error:
	var err := save(TownSlot.Kind.AUTO)
	if is_on and err == OK:
		slot = slots.make_new()
	return err


## Saves soon, at most once every few seconds
func ask_to_save() -> void:
	_is_wanted = true


## Saves right now. An autosave is skipped if nothing has happened since the last save, so that
## looking at an older save doesn't replace a newer autosave.
func save(kind: TownSlot.Kind) -> Error:
	if not is_on or session == null:
		return OK
	_is_wanted = false
	_since_save = 0.0
	var file := TownSaveFile.for_run(session.run)
	var state := _state_of(file)
	if kind == TownSlot.Kind.AUTO and state == _saved_state or state == _hand_state:
		return OK
	var err := slot.write(file, kind)
	if err == OK:
		_saved_state = state
		if kind == TownSlot.Kind.HAND:
			_hand_state = state
	else:
		# Tries again at the next chance
		_is_wanted = true
		push_warning("Couldn't save the town run in %s (error %d)." % [slot.folder, err])
	if kind == TownSlot.Kind.AUTO:
		autosaved.emit("" if err == OK else FAILED)
	return err


func _process(delta: float) -> void:
	if not is_on or session == null:
		return
	session.run.seconds_played += delta
	_since_save += delta
	if _since_save > LONGEST or _is_wanted and _since_save > SOONEST:
		save(TownSlot.Kind.AUTO)


func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_CLOSE_REQUEST or not is_on or session == null:
		return
	if save(TownSlot.Kind.AUTO) == OK:
		quit.call()
	else:
		_ask_before_closing()


func _ask_before_closing() -> void:
	if _closing == null:
		_closing = ConfirmationDialog.new()
		_closing.process_mode = Node.PROCESS_MODE_ALWAYS
		_closing.title = CLOSE_TITLE
		_closing.ok_button_text = "Leave anyway"
		_closing.cancel_button_text = "Stay"
		_closing.confirmed.connect(func() -> void: quit.call())
		add_child(_closing)
	var last := slots.find(slot.id).newest()
	_closing.dialog_text = CLOSE_WORDS % (last.summary() if last != null else "you started")
	_closing.popup_centered()


## Going back to an older save starts replacing autosaves, so one that is further on is kept
func _keep_what_is_ahead(file: TownSaveFile) -> void:
	var auto: TownSaveFile = slot.files.get(TownSlot.Kind.AUTO)
	if auto != null and auto.saved_at > file.saved_at:
		slot.keep_as_it_was(auto)


func _state_of(file: TownSaveFile) -> int:
	return file.fingerprint(NO_NEWS)
