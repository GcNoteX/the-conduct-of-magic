@tool
class_name StoryPictures
extends RefCounted

## Finds the town's pictures by what their names start with

const FOLDER := "res://town/art"
const EXTENSIONS: Array[String] = ["webp", "png", "jpg", "svg"]
## Pictures of people, which are left out when looking for anything else
const PEOPLE: Array[String] = ["portrait_", "face_", "figure_"]
## The map itself, which is never laid on the map
const MAPS: Array[String] = ["map", "map_title"]


static func find(prefix: String) -> Array[String]:
	var out: Array[String] = []
	if not DirAccess.dir_exists_absolute(FOLDER):
		return out
	for file in ResourceLoader.list_directory(FOLDER):
		if file.get_extension() in EXTENSIONS and _matches(file, prefix):
			out.append(FOLDER.path_join(file))
	return out


static func _matches(file: String, prefix: String) -> bool:
	if not prefix.is_empty():
		return file.begins_with(prefix)
	if file.get_basename() in MAPS:
		return false
	return not PEOPLE.any(func(start: String) -> bool: return file.begins_with(start))
