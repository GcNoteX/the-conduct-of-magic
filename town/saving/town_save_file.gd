class_name TownSaveFile
extends RefCounted

## One saved town run in a file: what to show about it in a list, and the run itself. Files are
## JSON, so they hold only data.

## Written by a newer version of the game, so this one can't open it
const TOO_NEW := "This was saved by a newer version of the game, so it can’t be opened here."
const MISSING_NOTE := "Some of what you had isn’t in the game any more: %s."
const KIND := "town run"
const UNKNOWN_TIME := 0.0

var path := ""
var version := TownSaveSteps.VERSION
## When it was saved, in seconds since 1970
var saved_at := UNKNOWN_TIME
## What opening it changed or left out, to tell the player
var notes: PackedStringArray = []

## The run as plain data (see TownSaveCodec)
var _run: Dictionary = {}


## Reads a file, or returns null if it isn't a whole save
static func open(from: String) -> TownSaveFile:
	if not FileAccess.file_exists(from):
		return null
	var text := FileAccess.get_file_as_string(from)
	var out := TownSaveFile.new()
	out.path = from
	if from.get_extension() == "tres":
		out._run = OldTownSave.read(text)
		out.version = OldTownSave.version_of(out._run)
		out.saved_at = FileAccess.get_modified_time(from)
		return out if not out._run.is_empty() else null
	var json := JSON.new()
	if json.parse(text) != OK:
		return null
	var data: Variant = JSON.to_native(json.data)
	if data is not Dictionary or data.get("what") != KIND:
		return null
	if data.get("version") is not int or data.get("run") is not Dictionary:
		return null
	out.version = data["version"]
	out.saved_at = float(data.get("saved_at", UNKNOWN_TIME))
	out._run = data["run"]
	return out


static func is_whole(file: String) -> bool:
	return open(file) != null


## A new file for a run that is being played
static func for_run(run: TownRun) -> TownSaveFile:
	var out := TownSaveFile.new()
	out.saved_at = Time.get_unix_time_from_system()
	out._run = TownSaveCodec.new().encode(run)
	return out


func as_text() -> String:
	var data := {"what": KIND, "version": version, "saved_at": saved_at, "run": _run}
	return JSON.stringify(JSON.from_native(data), "\t", false, true)


## A number that changes when anything in the run does, apart from some fields
func fingerprint(without: Array[String]) -> int:
	var data := _run.duplicate()
	for field in without:
		data.erase(field)
	return var_to_str(data).hash()


func can_be_opened() -> bool:
	return version <= TownSaveSteps.VERSION


## The run, brought up to date and made to fit the town as it is now. Null if it can't be used.
func to_run(town: TownDefinition) -> TownRun:
	notes.clear()
	if not can_be_opened():
		notes.append(TOO_NEW)
		return null
	var data: Dictionary = _run.duplicate(true)
	notes.append_array(TownSaveSteps.bring_up_to_date(data, version))
	var codec := TownSaveCodec.new()
	var run := codec.decode_run(data)
	if run == null:
		return null
	notes.append_array(TownSaveFit.fit(run, town))
	if not codec.missing.is_empty():
		var names: Dictionary[String, bool] = {}
		for thing in codec.missing:
			names[thing] = true
		notes.append(MISSING_NOTE % ", ".join(names.keys()))
	return run


# For lists


func minutes() -> float:
	return _number("minutes")


func day() -> int:
	return TownClock.day_of(minutes())


func gold() -> int:
	return int(_number("gold"))


func seconds_played() -> float:
	return _number("seconds_played")


func position() -> Vector2:
	var at: Variant = _run.get("position")
	return at if at is Vector2 else Vector2.ZERO


func finished() -> Array[StringName]:
	var out: Array[StringName] = []
	var marks: Variant = _run.get("finished")
	if marks is Array:
		out.assign(marks.filter(func(mark: Variant) -> bool: return mark is StringName))
	return out


func summary() -> String:
	return "Day %d, %s gold" % [day(), CandlelitStyles.number(gold())]


func _number(field: String) -> float:
	var value: Variant = _run.get(field)
	return float(value) if value is float or value is int else 0.0
