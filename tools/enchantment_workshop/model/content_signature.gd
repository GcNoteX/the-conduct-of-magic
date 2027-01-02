@tool
class_name ContentSignature
extends RefCounted

## Tells whether two pieces of content say the same thing. Anything with its own file counts by
## where it is; everything else counts by what is in it.


## Everything in a resource, as text. The same text means the game can't tell them apart.
static func of(resource: Resource) -> String:
	if resource == null:
		return "none"
	var script: Script = resource.get_script()
	var parts: PackedStringArray = [script.resource_path if script else resource.get_class()]
	for field in fields(resource):
		parts.append("%s=%s" % [field, of_value(resource.get(field))])
	return "{%s}" % ";".join(parts)


static func of_value(value: Variant) -> String:
	if value is Resource:
		return value.resource_path if has_own_file(value) else of(value)
	if value is Array:
		var parts := (value as Array).map(of_value)
		return "[%s]" % ",".join(parts)
	if value is Dictionary:
		var parts: PackedStringArray = []
		for key: Variant in value:
			parts.append("%s:%s" % [of_value(key), of_value(value[key])])
		parts.sort()
		return "<%s>" % ",".join(parts)
	return var_to_str(value)


## Whether it is kept in a file of its own, rather than inside another resource's file
static func has_own_file(resource: Resource) -> bool:
	return not resource.resource_path.is_empty() and not resource.resource_path.contains("::")


## The properties a designer sets, in the order the script lists them
static func fields(resource: Resource) -> Array[StringName]:
	var out: Array[StringName] = []
	for property in resource.get_property_list():
		var usage: int = property.usage
		if usage & PROPERTY_USAGE_SCRIPT_VARIABLE and usage & PROPERTY_USAGE_STORAGE:
			out.append(property.name)
	return out
