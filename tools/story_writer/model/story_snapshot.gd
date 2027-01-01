@tool
class_name StorySnapshot
extends RefCounted

## Describes what a resource says as one piece of text, to tell whether anything in it changed.
## New fields are included by themselves.


## The names of everything a resource saves that its script defines
static func stored_properties(thing: Resource) -> Array[StringName]:
	var out: Array[StringName] = []
	for property in thing.get_property_list():
		var usage: int = property.usage
		if usage & PROPERTY_USAGE_SCRIPT_VARIABLE and usage & PROPERTY_USAGE_STORAGE:
			out.append(StringName(property.name))
	return out


## Everything in a file, with what other files hold only as their paths
static func text_of(file: Resource) -> String:
	var out: PackedStringArray = []
	_add(out, file, true)
	return "\n".join(out)


## The same for anything a property can hold
static func text_of_value(value: Variant) -> String:
	var out: PackedStringArray = []
	_add(out, value)
	return "\n".join(out)


static func _add(out: PackedStringArray, value: Variant, is_top: bool = false) -> void:
	if value is Resource:
		if not is_top and not value.is_built_in():
			out.append(value.resource_path)
			return
		out.append("{")
		for property in stored_properties(value):
			out.append(property)
			_add(out, value.get(property))
		out.append("}")
	elif value is Array:
		out.append("[")
		for part: Variant in value:
			_add(out, part)
		out.append("]")
	elif value is Dictionary:
		out.append("<")
		for key: Variant in value:
			_add(out, key)
			_add(out, value[key])
		out.append(">")
	else:
		out.append(var_to_str(value))
