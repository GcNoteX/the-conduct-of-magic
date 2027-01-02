@tool
class_name WorkshopLibrary
extends RefCounted

## Everything the workshop works on, as drafts. Nothing here touches the game's files until it is
## saved.

const CONTENT := "res://enchanting/content/"
const TOWN_PATH := "res://town/content/town.tres"
const FOLDERS: Dictionary[WorkshopItem.Kind, String] = {
	WorkshopItem.Kind.ENCHANTMENT: "enchantments",
	WorkshopItem.Kind.REAGENT: "reagents",
	WorkshopItem.Kind.ESSENCE: "essences",
}

## Stands for any type in an enchantment
const ANY_NODE: NodeType = preload("res://enchanting/rules/any_node.tres")

var items: Array[WorkshopItem] = []
var node_types: Array[NodeType] = []
var town: TownDefinition
var history := WorkshopHistory.new()

var _content: String


func _init(content: String = CONTENT, town_path: String = TOWN_PATH) -> void:
	_content = content
	if ResourceLoader.exists(town_path):
		town = load(town_path)
	for file in _files_in(CONTENT + "node_types"):
		node_types.append(load(file))
	# Plain first: it is what most nodes are
	node_types.sort_custom(
		func(a: NodeType, b: NodeType) -> bool:
			return (a.id == &"plain") if (a.id == &"plain") != (b.id == &"plain") else a.id < b.id
	)
	refresh()


## Reads files that are new, and files that changed where nothing was being worked on
func refresh() -> void:
	for kind in FOLDERS:
		for file in _files_in(_content + FOLDERS[kind]):
			var item := find_path(file)
			if item == null:
				item = WorkshopItem.from_file(kind, file)
				items.append(item)
				_read_worth(item)
			elif item.changed_outside() and not item.is_changed():
				ResourceLoader.load(file, "", ResourceLoader.CACHE_MODE_REPLACE)
				item.read_file()
				_read_worth(item)
				# Undoing further would bring back the file as it was before
				history.forget(item)
	for item: WorkshopItem in items.duplicate():
		if item.is_new() or FileAccess.file_exists(item.path):
			continue
		if item.is_changed() and not item.deleted:
			# The file went, such as with another git branch, but not the work on it
			forget_file(item)
		else:
			items.erase(item)


func _read_worth(item: WorkshopItem) -> void:
	if item.kind == WorkshopItem.Kind.ENCHANTMENT and town != null:
		item.worth = town.shape_worth.get(item.saved, 0)
		item.saved_worth = item.worth


## The items of one kind that haven't been deleted
func of_kind(kind: WorkshopItem.Kind) -> Array[WorkshopItem]:
	return items.filter(
		func(item: WorkshopItem) -> bool: return item.kind == kind and not item.deleted
	)


func shapes() -> Array[EnchantmentShape]:
	var out: Array[EnchantmentShape] = []
	for item in of_kind(WorkshopItem.Kind.ENCHANTMENT):
		out.append(item.draft)
	return out


func reagents() -> Array[ReagentDefinition]:
	var out: Array[ReagentDefinition] = []
	for item in of_kind(WorkshopItem.Kind.REAGENT):
		out.append(item.draft)
	return out


func essences() -> Array[EssenceDefinition]:
	var out: Array[EssenceDefinition] = []
	for item in of_kind(WorkshopItem.Kind.ESSENCE):
		out.append(item.draft)
	return out


func find_path(path: String) -> WorkshopItem:
	for item in items:
		if item.path == path and not path.is_empty():
			return item
	return null


func find_id(kind: WorkshopItem.Kind, id: StringName) -> WorkshopItem:
	for item in of_kind(kind):
		if item.draft.id == id:
			return item
	return null


func item_of(draft: Resource) -> WorkshopItem:
	for item in items:
		if item.draft == draft:
			return item
	return null


func changed_items() -> Array[WorkshopItem]:
	return items.filter(func(item: WorkshopItem) -> bool: return item.is_changed())


func plain() -> NodeType:
	return node_types[0]


func add(kind: WorkshopItem.Kind, draft: Resource) -> WorkshopItem:
	var item := WorkshopItem.new(kind, draft)
	item.deleted = true
	items.append(item)
	history.begin(item, "Add %s" % item.title())
	item.deleted = false
	history.commit()
	return item


func delete(item: WorkshopItem) -> void:
	history.begin(item, "Delete %s" % item.title())
	item.deleted = true
	history.commit()


## Puts one item back to what is in its file, as a step that can be undone
func revert(item: WorkshopItem) -> void:
	history.begin(item, "Put %s back" % item.title())
	item.draft = item.saved.duplicate(true)
	item.worth = item.saved_worth
	history.commit()


## An id nothing else of that kind uses, made from a name: "Frost Bite" becomes frost_bite
func free_id(kind: WorkshopItem.Kind, name: String, except: WorkshopItem = null) -> StringName:
	var base := ""
	for letter in name.strip_edges().to_lower().replace("’", "").replace("'", ""):
		if letter in "abcdefghijklmnopqrstuvwxyz0123456789":
			base += letter
		elif not base.is_empty() and not base.ends_with("_"):
			base += "_"
	base = base.trim_suffix("_")
	if base.is_empty():
		base = "unnamed"
	var out := base
	var number := 2
	while _id_taken(kind, out, except):
		out = "%s_%d" % [base, number]
		number += 1
	return StringName(out)


## Called after an item's file was removed. Undoing that brings it back as something new.
func forget_file(item: WorkshopItem) -> void:
	item.path = ""
	item.saved = null
	item.saved_worth = 0


func file_for(item: WorkshopItem) -> String:
	if not item.is_new():
		return item.path
	return "%s%s/%s.tres" % [_content, FOLDERS[item.kind], item.draft.id]


func _id_taken(kind: WorkshopItem.Kind, id: String, except: WorkshopItem) -> bool:
	for item in items:
		if item == except or item.kind != kind or (item.deleted and item.is_new()):
			continue
		if item.draft.id == id or item.path.get_file().get_basename() == id:
			return true
	return false


static func _files_in(folder: String) -> Array[String]:
	var out: Array[String] = []
	for file in ResourceLoader.list_directory(folder):
		if file.ends_with(".tres"):
			out.append(folder.path_join(file))
	out.sort()
	return out
