class_name TownSaveSteps
extends RefCounted

## Brings an older town save up to date, one version at a time. Each step changes the run's plain
## data (see TownSaveCodec) from one version to the next, and may say what it left out.
##
## A new exported field needs no step: older saves get its usual value. Add one when something
## saved gets a new meaning or name, such as a quest whose id changes: raise VERSION, add a
## function at the end of STEPS, and keep a save of the old version in tests/fixtures/town_saves.

const VERSION := 3
## What the bridge request of version 1 was called, and the quest that took its place
const BRIDGE := &"bridge"
const REQUEST_TAKEN := 1
const GONE_REQUESTS := (
	"What you’d promised people before is off your list. The people with a “!” on the map have"
	+ " taken its place."
)


## Changes `run` in place. Returns what the player should be told.
static func bring_up_to_date(run: Dictionary, version: int) -> PackedStringArray:
	var notes: PackedStringArray = []
	# STEPS[0] goes from version 1 to version 2, and so on
	var steps: Array[Callable] = [_from_1, _from_2]
	for i in range(maxi(version, 1) - 1, VERSION - 1):
		steps[i].call(run, notes)
	return notes


## Version 2 swapped the timed requests for quests. Nothing was ever handed over before a request
## was done, so the player keeps all their goods. The bridge stays mended.
static func _from_1(run: Dictionary, notes: PackedStringArray) -> void:
	var requests: Variant = run.get("requests")
	if requests is Array:
		var is_taken := func(r: Variant) -> bool:
			return r is Dictionary and r.get("state") == REQUEST_TAKEN
		if requests.any(is_taken):
			notes.append(GONE_REQUESTS)
	for gone: String in ["requests", "last_ended", "helped", "missed"]:
		run.erase(gone)
	var finished: Variant = run.get("finished")
	if finished is Array and BRIDGE in finished:
		run["quest_answers"] = {BRIDGE: PackedInt32Array([0])}


## Version 3 left Godot's own file format, which wrote an item's traits out in full. Now they
## point at the essence that gives them.
static func _from_2(run: Dictionary, _notes: PackedStringArray) -> void:
	run.erase("format_version")
	_point_at_traits(run)


static func _point_at_traits(data: Variant) -> void:
	if data is Array:
		data.map(_point_at_traits)
	if data is not Dictionary:
		return
	data.values().map(_point_at_traits)
	var essence: Variant = data.get("essence")
	if data.get("kind") != "EnchantingDesign" or essence is not Dictionary:
		return
	var traits: Array = []
	for old: Variant in data.get("traits", []):
		if old is Dictionary and old.has("id"):
			traits.append({"at": essence.get("at", ""), "part": old["id"]})
	data["traits"] = traits
