class_name TownSounds
extends Node

## Everything heard in the town prototype apart from the music: the sounds of the place, the
## player's footsteps, money and goods, quests, panels, and sleeping. It watches the session and
## the screens, so neither has to know about sound.

## How much of the place is heard while the player is busy with something else
const WHILE_ENCHANTING := 0.4
const WHILE_ASLEEP := 0.3

@export var places: Array[AmbienceLayer] = []

var session: TownSession

var _ambience := AmbiencePlayer.new()
var _footsteps := Footsteps.new()
var _stall_sounds := StallSounds.new()
var _panels: Array[Control] = []
var _rest: RestPanel
var _stall: StallScreen
var _enchanting: EnchantingScreen
var _open_panel: Control
var _was_asleep := false
# What the run was like when it last changed
var _spent := 0
var _carried := 0
var _shapes := 0
var _had_house := false


func _ready() -> void:
	_ambience.layers = places
	add_child(_ambience)
	add_child(_footsteps)
	add_child(_stall_sounds)


## Says which screens to listen to. Call it once, when they're there.
func watch(
	panels: Array[Control], rest: RestPanel, stall: StallScreen, enchanting: EnchantingScreen
) -> void:
	_panels = panels
	_rest = rest
	_stall = stall
	_enchanting = enchanting
	stall.visibility_changed.connect(_on_stall_changed, CONNECT_DEFERRED)


func show_session(new_session: TownSession) -> void:
	session = new_session
	session.changed.connect(_on_changed)
	session.quests.moved_on.connect(_on_moved_on)
	_footsteps.show_session(session)
	_remember()


func _process(_delta: float) -> void:
	if session == null:
		return
	_check_panels()
	var loudness := 1.0
	if _was_asleep:
		loudness = WHILE_ASLEEP
	elif _enchanting != null and _enchanting.visible:
		loudness = WHILE_ENCHANTING
	var darkness := TownClock.darkness(session.run.minutes)
	_ambience.listen(session.run.position, darkness, loudness)


func _check_sleep() -> void:
	var is_asleep := _rest != null and _rest.is_asleep()
	if is_asleep != _was_asleep:
		_was_asleep = is_asleep
		if not is_asleep:
			# A short nap is over before its tune is
			SoundPlayer.stop(Sounds.FALLING_ASLEEP)
		SoundPlayer.play(Sounds.FALLING_ASLEEP if is_asleep else Sounds.WAKING_UP)


## Looks once a frame, because going from one panel to another closes one and opens the next, and
## that is one sound. A panel still fading out is already closed.
func _check_panels() -> void:
	_check_sleep()
	if _enchanting == null:
		return
	var now: Control = _enchanting if _enchanting.visible else null
	for panel in _panels:
		if not PanelEaser.is_leaving(panel):
			now = panel
	if now == _open_panel:
		return
	_open_panel = now
	if now != null:
		SoundPlayer.play(Sounds.PANEL_OPEN)
	elif not SoundPlayer.has_just_played():
		SoundPlayer.play(Sounds.PANEL_CLOSE)


func play_drawer(is_open: bool) -> void:
	SoundPlayer.play(Sounds.PANEL_OPEN if is_open else Sounds.PANEL_CLOSE)


func _on_stall_changed() -> void:
	if _stall.visible:
		_stall_sounds.watch(_stall.stall)
	SoundPlayer.play(Sounds.STALL_SET_UP if _stall.visible else Sounds.STALL_PACKED)


func _on_moved_on(quest: QuestDefinition, _choice: QuestChoice) -> void:
	SoundPlayer.play(Sounds.QUEST_DONE if session.quests.is_done(quest) else Sounds.QUEST_STEP)


## The clock changes the session every frame, so this mostly finds nothing new
func _on_changed() -> void:
	var run := session.run
	# A quest, a sale or an enchantment already said what happened
	var was_heard := SoundPlayer.has_just_played()
	if session.has_house() and not _had_house:
		SoundPlayer.play(Sounds.HOUSE_BOUGHT)
	elif run.spent > _spent:
		SoundPlayer.play(Sounds.COINS_PAID)
	if run.shapes.size() > _shapes and not was_heard:
		SoundPlayer.play(Sounds.SOMETHING_LEARNED)
	elif _count_carried() != _carried and not was_heard:
		SoundPlayer.play(Sounds.GOODS)
	_remember()


func _remember() -> void:
	_spent = session.run.spent
	_carried = _count_carried()
	_shapes = session.run.shapes.size()
	_had_house = session.has_house()


func _count_carried() -> int:
	var out := 0
	for carried in session.run.bag.contents:
		out += carried.count
	return out
