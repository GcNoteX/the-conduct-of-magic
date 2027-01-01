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

## How the pictures of items end, and how those of stalls start
const ITEMS: Array[String] = ["_dagger", "_shield", "_ring", "_amulet", "timber"]
const STALL := "stall_"
const ON_MAP := "_on_map"
## The table in front of the player, which isn't behind anybody
const TABLE := "stall_table"
## Where the pictures of reagents are
const REAGENTS_FOLDER := "res://enchanting/art"


static func find(prefix: String) -> Array[String]:
	var out: Array[String] = []
	if not DirAccess.dir_exists_absolute(FOLDER):
		return out
	for file in ResourceLoader.list_directory(FOLDER):
		if file.get_extension() in EXTENSIONS and _matches(file, prefix):
			out.append(FOLDER.path_join(file))
	return out


## Pictures for goods: those made for items and reagents, or all the others
static func find_icons(is_item: bool) -> Array[String]:
	var out := find("").filter(
		func(path: String) -> bool:
			var name := path.get_file().get_basename()
			return ITEMS.any(func(end: String) -> bool: return name.ends_with(end)) == is_item
	)
	if is_item:
		for file in ResourceLoader.list_directory(REAGENTS_FOLDER):
			if file.get_extension() in EXTENSIONS:
				out.append(REAGENTS_FOLDER.path_join(file))
	return out


## Whether a picture was made to lie on the map, and not to show an item or a stall
static func is_for_map(path: String) -> bool:
	var name := path.get_file().get_basename()
	if name.ends_with(ON_MAP):
		return true
	return not (
		name.begins_with(STALL) or ITEMS.any(func(end: String) -> bool: return name.ends_with(end))
	)


static func _matches(file: String, prefix: String) -> bool:
	if not prefix.is_empty():
		return file.begins_with(prefix) and not (ON_MAP in file or file.begins_with(TABLE))
	if file.get_basename() in MAPS:
		return false
	return not PEOPLE.any(func(start: String) -> bool: return file.begins_with(start))
