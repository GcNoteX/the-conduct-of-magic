class_name OldTownSave
extends RefCounted

## Reads the .tres files the town prototype saved up to version 2, as plain data in the form
## TownSaveCodec writes. It only reads the text: nothing is opened as a resource, so it works
## for things that aren't in the game any more, and no code in the file can run.

const RUN_CLASS := "TownRun"
## Values weren't written when they were the usual ones, and these were the usual ones then
const USUAL: Dictionary[String, Variant] = {
	"minutes": 480.0, "energy": 100.0, "luck": 1, "gold": 0, "earned": 0, "spent": 0
}
## Only version 1 had these. The version itself wasn't written down.
const FIRST_VERSION_ONLY: Array[String] = ["last_ended", "helped", "missed"]
const FIRST_REQUEST := "TownRequest"
const OUTSIDE_MARK := "@outside:"
const PART_MARK := "@part:"

## Things kept in their own files: id to {"at": path, "uid": uid}
var _outside: Dictionary[String, Dictionary] = {}
## Things written inside the save: id to their fields
var _parts: Dictionary[String, Dictionary] = {}
## Parts being put together now, so one that holds itself can't go on forever
var _open_parts: Array[String] = []


## The run in a file's text, or an empty dictionary if it isn't a whole town save
static func read(text: String) -> Dictionary:
	if not text.contains('script_class="%s"' % RUN_CLASS) or not SaveStore.is_plain(text):
		return {}
	return OldTownSave.new()._read(text)


static func version_of(run: Dictionary) -> int:
	if run.has("format_version"):
		return run["format_version"]
	if FIRST_VERSION_ONLY.any(func(field: String) -> bool: return run.has(field)):
		return 1
	for request: Variant in run.get("requests", []):
		if request is Dictionary and request.get("kind") == FIRST_REQUEST:
			return 1
	return 2


func _read(text: String) -> Dictionary:
	var fields: Dictionary = {}
	var has_run := false
	var waiting := ""
	for line in text.split("\n"):
		if waiting.is_empty():
			if line.begins_with("["):
				has_run = has_run or line.begins_with("[resource]")
				fields = _start_section(line)
				continue
			if not line.contains(" = "):
				continue
		waiting += line + "\n"
		if _is_complete(waiting):
			var cut := waiting.find(" = ")
			fields[waiting.left(cut)] = _value_of(waiting.substr(cut + 3))
			waiting = ""
	# A file that stops in the middle of a value, or before the run itself, was cut short
	if not has_run or not waiting.is_empty():
		return {}
	var out: Dictionary = _put_together(fields)
	out.merge(USUAL)
	return out


func _start_section(line: String) -> Dictionary:
	var about: Dictionary[String, String] = {}
	for found in RegEx.create_from_string('(\\w+)="([^"]*)"').search_all(line):
		about[found.get_string(1)] = found.get_string(2)
	var fields: Dictionary = {}
	if line.begins_with("[ext_resource"):
		_outside[about.get("id", "")] = {"at": about.get("path", ""), "uid": about.get("uid", "")}
	elif line.begins_with("[sub_resource"):
		_parts[about.get("id", "")] = fields
	return fields


## Whether every quote and bracket opened in some text is closed again
func _is_complete(text: String) -> bool:
	var depth := 0
	var is_quoted := false
	var i := 0
	while i < text.length():
		var letter := text[i]
		if is_quoted and letter == "\\":
			i += 1
		elif letter == '"':
			is_quoted = not is_quoted
		elif not is_quoted and letter in "([{":
			depth += 1
		elif not is_quoted and letter in ")]}":
			depth -= 1
		i += 1
	return depth == 0 and not is_quoted


## A value as plain data, with a marked string wherever it names another resource
func _value_of(text: String) -> Variant:
	# Quotes inside strings have a backslash before them, so this can't match in the middle of one
	var out := RegEx.create_from_string('\\bExtResource\\("([^"\\\\]*)"\\)').sub(
		text, '"%s$1"' % OUTSIDE_MARK, true
	)
	out = RegEx.create_from_string('\\bSubResource\\("([^"\\\\]*)"\\)').sub(
		out, '"%s$1"' % PART_MARK, true
	)
	out = RegEx.create_from_string('\\bArray\\["%s[^"]*"\\]' % OUTSIDE_MARK).sub(
		out, "Array[String]", true
	)
	return str_to_var(out.strip_edges())


func _put_together(value: Variant) -> Variant:
	if value is Dictionary:
		var out := {}
		for key: Variant in value:
			if key is String and key == "script":
				out["kind"] = _kind_of(value[key])
			else:
				out[_put_together(key)] = _put_together(value[key])
		return out
	if value is Array:
		return Array(value, TYPE_NIL, &"", null).map(_put_together)
	if value is String and value.begins_with(OUTSIDE_MARK):
		return _outside.get(value.trim_prefix(OUTSIDE_MARK))
	if value is String and value.begins_with(PART_MARK):
		return _part(value.trim_prefix(PART_MARK))
	return value


func _part(id: String) -> Variant:
	if not _parts.has(id) or id in _open_parts:
		return null
	_open_parts.append(id)
	var out: Variant = _put_together(_parts[id])
	_open_parts.erase(id)
	return out


## The class a script is for, going by its file name
func _kind_of(script: Variant) -> String:
	if script is not String:
		return ""
	var file: Dictionary = _outside.get(script.trim_prefix(OUTSIDE_MARK), {})
	return String(file.get("at", "")).get_file().get_basename().to_pascal_case()
