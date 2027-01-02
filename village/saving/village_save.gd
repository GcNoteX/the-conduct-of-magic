class_name VillageSave
extends RefCounted

## Keeps the one village run there is in a file. It is plain data, like the town's saves, and the
## saves before it are kept beside it (see SaveStore).

const PATH := "user://village/run.json"
const KIND := "village run"
const VERSION := 1
## What a village save holds in full, besides what town saves do (see TownSaveCodec)
const KINDS: Dictionary[StringName, GDScript] = {
	&"VillageRun": preload("res://village/rules/village_run.gd"),
	&"ShopOrder": preload("res://village/rules/shop_order.gd"),
	&"VisitorLook": preload("res://village/rules/visitor_look.gd"),
	&"DayNotes": preload("res://village/rules/day_notes.gd"),
}
const NEEDS: Dictionary[StringName, Array] = {
	&"ShopOrder": ["look", "goods", "shape"],
	&"VisitorLook": ["body", "head"],
}

var path := PATH


func _init(new_path: String = PATH) -> void:
	path = new_path


func exists() -> bool:
	return not SaveStore.newest_good(path, _is_good).is_empty()


func write(run: VillageRun) -> Error:
	var data := {
		"what": KIND, "version": VERSION, "run": TownSaveCodec.new(KINDS, NEEDS).encode(run)
	}
	var text := JSON.stringify(JSON.from_native(data), "\t", false, true)
	return SaveStore.write_text(path, text, _is_good)


## The saved run, or null if there is none that this version can open
func read() -> VillageRun:
	var file := SaveStore.newest_good(path, _is_good)
	if file.is_empty():
		return null
	return TownSaveCodec.new(KINDS, NEEDS).decode(_open(file)["run"], &"VillageRun") as VillageRun


static func _is_good(file: String) -> bool:
	var data := _open(file)
	return (
		data.get("what") == KIND
		and data.get("version") is int
		and data["version"] <= VERSION
		and data.get("run") is Dictionary
	)


static func _open(file: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(file)) != OK:
		return {}
	var data: Variant = JSON.to_native(json.data)
	return data if data is Dictionary else {}
