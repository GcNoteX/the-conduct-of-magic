class_name TownSaveCodec
extends RefCounted

## Turns a town or village run into plain data and back. The game's own things (goods, quests,
## enchantments) are written as where to find them, and everything the player made or changed is
## written out in full. Every exported field is included, so a new one is saved without anything
## to add here.
##
## Anything that can't be found again is left out and listed in `missing`; the rest still loads.

## The classes a save may hold in full. Nothing else is ever created from a file.
const KINDS: Dictionary[StringName, GDScript] = {
	&"TownRun": preload("res://town/rules/town_run.gd"),
	&"TownBag": preload("res://town/rules/town_bag.gd"),
	&"CarriedGoods": preload("res://town/rules/carried_goods.gd"),
	&"StallRequest": preload("res://town/rules/stall_request.gd"),
	&"EnchantingDesign": preload("res://enchanting/rules/enchanting_design.gd"),
	&"PlacedEnchantment": preload("res://enchanting/rules/placed_enchantment.gd"),
	&"EnchantingDraft": preload("res://town/rules/enchanting_draft.gd"),
}
## Without these, a thing is no use and is left out whole
const NEEDS: Dictionary[StringName, Array] = {
	&"CarriedGoods": ["goods"],
	&"StallRequest": ["need", "spot"],
	&"EnchantingDesign": ["essence"],
	&"PlacedEnchantment": ["shape"],
}
const OWN_FILES := "res://"
## Between a file and a thing written inside it, in Godot's own paths
const INSIDE := "::"

## Files of things that aren't in the game any more
var missing: PackedStringArray = []

var _kinds := KINDS.duplicate()
var _needs := NEEDS.duplicate()


## Takes more classes a save may hold, and what each can't do without (see VillageSave)
func _init(
	more_kinds: Dictionary[StringName, GDScript] = {},
	more_needs: Dictionary[StringName, Array] = {}
) -> void:
	_kinds.merge(more_kinds)
	_needs.merge(more_needs)


func encode(value: Variant) -> Variant:
	if value is Resource:
		return _encode_resource(value)
	if value is Array:
		return Array(value, TYPE_NIL, &"", null).map(encode)
	if value is Dictionary:
		var out := {}
		for key: Variant in value:
			out[encode(key)] = encode(value[key])
		return out
	return value


func decode_run(data: Dictionary) -> TownRun:
	return decode(data, &"TownRun") as TownRun


## Anything else that was encoded in full, such as a village run, or null if it isn't one
func decode(data: Dictionary, kind: StringName) -> Resource:
	return _decode_part(data, kind)


static func saved_fields(thing: Object) -> Array[Dictionary]:
	return thing.get_property_list().filter(
		func(p: Dictionary) -> bool:
			var wanted := PROPERTY_USAGE_SCRIPT_VARIABLE | PROPERTY_USAGE_STORAGE
			return p.usage & wanted == wanted
	)


static func is_a(thing: Resource, kind: StringName) -> bool:
	var script := thing.get_script() as Script
	while script != null:
		if script.get_global_name() == kind:
			return true
		script = script.get_base_script()
	return thing.is_class(kind)


func _encode_resource(thing: Resource) -> Dictionary:
	var path := thing.resource_path
	if path.begins_with(OWN_FILES):
		var out := {"at": path.get_slice(INSIDE, 0)}
		if path.contains(INSIDE):
			out["part"] = thing.get(&"id")
			return out
		if &"id" in thing:
			out["id"] = thing.get(&"id")
		var uid := ResourceLoader.get_resource_uid(path)
		if uid != ResourceUID.INVALID_ID:
			out["uid"] = ResourceUID.id_to_text(uid)
		return out
	var kind := (thing.get_script() as Script).get_global_name()
	assert(_kinds.has(kind), "%s has to be in TownSaveCodec.KINDS to be saved" % kind)
	var out := {"kind": String(kind)}
	for field in saved_fields(thing):
		out[field.name] = encode(thing.get(field.name))
	return out


## Anything a field of `kind` may hold, or null if it can't be found or doesn't belong there
func _decode(data: Variant, kind: StringName) -> Resource:
	if data is not Dictionary:
		return null
	if data.has("at"):
		var found := _find(data, kind)
		if found == null:
			missing.append(String(data["at"]).get_file().get_basename().capitalize().to_lower())
		return found
	return _decode_part(data, kind)


func _decode_part(data: Dictionary, kind: StringName) -> Resource:
	if data.get("kind") != String(kind) or not _kinds.has(kind):
		return null
	var out: Resource = _kinds[kind].new()
	for field in saved_fields(out):
		if data.has(field.name):
			_fill(out, field, data[field.name])
	for need: String in _needs.get(kind, []):
		if out.get(need) == null:
			return null
	return out


func _fill(thing: Resource, field: Dictionary, data: Variant) -> void:
	var now: Variant = thing.get(field.name)
	match field.type:
		TYPE_OBJECT:
			thing.set(field.name, _decode(data, field.class_name))
		TYPE_ARRAY:
			if data is Array:
				_fill_list(now, data)
		TYPE_DICTIONARY:
			if data is Dictionary:
				_fill_dictionary(now, data)
		_:
			if typeof(data) == field.type:
				thing.set(field.name, data)
			elif (
				data is int and field.type == TYPE_FLOAT or data is float and field.type == TYPE_INT
			):
				thing.set(field.name, type_convert(data, field.type))


func _fill_list(list: Array, data: Array) -> void:
	list.clear()
	for entry: Variant in data:
		if list.get_typed_builtin() == TYPE_OBJECT:
			var script := list.get_typed_script() as Script
			var thing := _decode(entry, script.get_global_name())
			if thing != null:
				list.append(thing)
		elif typeof(entry) == list.get_typed_builtin():
			list.append(entry)


func _fill_dictionary(filled: Dictionary, data: Dictionary) -> void:
	filled.clear()
	for key: Variant in data:
		if (
			typeof(key) == filled.get_typed_key_builtin()
			and typeof(data[key]) == filled.get_typed_value_builtin()
		):
			filled[key] = data[key]


## Looks for something of the game's own: where it was, where it was moved to, or under another
## file name in the same folder with the same id
func _find(data: Dictionary, kind: StringName) -> Resource:
	var path: String = data["at"]
	if not path.begins_with(OWN_FILES) or path.contains(".."):
		return null
	var file_kind := &"Resource" if data.has("part") else kind
	var found := _open(_moved_to(data), file_kind)
	if found == null:
		found = _open(path, file_kind)
	if found == null and data.has("id") and DirAccess.dir_exists_absolute(path.get_base_dir()):
		for file in ResourceLoader.list_directory(path.get_base_dir()):
			var other := _open(path.get_base_dir().path_join(file), kind)
			if other != null and other.get(&"id") == data["id"]:
				found = other
				break
	if found != null and data.has("part"):
		return _part_of(found, data["part"], kind)
	return found


func _moved_to(data: Dictionary) -> String:
	var uid := ResourceUID.text_to_id(String(data.get("uid", "")))
	return ResourceUID.get_id_path(uid) if ResourceUID.has_id(uid) else ""


func _open(path: String, kind: StringName) -> Resource:
	if not path.ends_with(".tres") or not ResourceLoader.exists(path):
		return null
	var out := ResourceLoader.load(path)
	return out if out != null and is_a(out, kind) else null


## Something written inside another thing's file, by its id, such as what molten steel can do
func _part_of(owner: Resource, id: Variant, kind: StringName) -> Resource:
	for field in saved_fields(owner):
		var held: Variant = owner.get(field.name)
		for thing: Variant in held if held is Array else [held]:
			if thing is Resource and is_a(thing, kind) and thing.get(&"id") == id:
				return thing
	return null
