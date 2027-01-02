@tool
class_name WorkshopItem
extends RefCounted

## One enchantment, reagent or essence being worked on: what is in its file, and a draft that only
## reaches the file when it is saved

enum Kind { ENCHANTMENT, REAGENT, ESSENCE }

var kind := Kind.ENCHANTMENT
## Where its file is, or "" if it has never been saved
var path: String = ""
## What the game uses now, or null if it has never been saved
var saved: Resource
var draft: Resource
## What people at a stall pay for it. Only enchantments have one.
var worth: int = 0
var saved_worth: int = 0
## Gone from the lists. Its file goes when this is saved.
var deleted := false
## The file as it was when it was read, to notice changes made somewhere else
var file_mark: String = ""

var _saved_signature: String = ""
var _draft_signature: String = ""


func _init(new_kind: Kind, new_draft: Resource) -> void:
	kind = new_kind
	draft = new_draft


static func from_file(new_kind: Kind, file: String) -> WorkshopItem:
	var out := WorkshopItem.new(new_kind, null)
	out.path = file
	out.read_file()
	return out


## Starts again from what is in the file
func read_file() -> void:
	saved = load(path)
	_clear_what_is_not_in_the_file()
	draft = saved.duplicate(true)
	file_mark = FileAccess.get_md5(path)
	_saved_signature = ContentSignature.of(saved)
	_draft_signature = ""


## Loading a file again leaves everything alone that the file no longer mentions
func _clear_what_is_not_in_the_file() -> void:
	var fresh := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	for property in fresh.get_property_list():
		if (
			property.usage & PROPERTY_USAGE_SCRIPT_VARIABLE
			and property.usage & PROPERTY_USAGE_STORAGE
		):
			var plain: Variant = fresh.get_script().get_property_default_value(property.name)
			if fresh.get(property.name) == plain and saved.get(property.name) != plain:
				saved.set(property.name, fresh.get(property.name))


## Called after the draft was written to its file
func settle() -> void:
	saved_worth = worth
	file_mark = FileAccess.get_md5(path)
	_saved_signature = ContentSignature.of(saved)
	_draft_signature = ""


func touch() -> void:
	_draft_signature = ""


func signature() -> String:
	if _draft_signature.is_empty():
		_draft_signature = ContentSignature.of(draft)
	return _draft_signature


func is_new() -> bool:
	return path.is_empty()


func is_changed() -> bool:
	if is_new():
		return not deleted
	return deleted or worth != saved_worth or signature() != _saved_signature


## Whether the game would play differently, not only look or read differently
func plays_differently() -> bool:
	if is_new() or deleted:
		return true
	var now: Resource = draft
	match kind:
		Kind.ENCHANTMENT:
			return shape_signature(now) != shape_signature(saved)
		Kind.REAGENT:
			return ContentSignature.of(now.growth) != ContentSignature.of(saved.growth)
	return essence_signature(now) != essence_signature(saved)


static func shape_signature(shape: EnchantmentShape) -> String:
	return ContentSignature.of_value([shape.cells, shape.types, shape.links])


static func essence_signature(essence: EssenceDefinition) -> String:
	return ContentSignature.of_value([essence.max_reagents, essence.rules, essence.traits])


func changed_outside() -> bool:
	return not is_new() and FileAccess.get_md5(path) != file_mark


func title() -> String:
	var name: String = draft.display_name
	return name if not name.strip_edges().is_empty() else "No name yet"


## Everything an undo step has to bring back
func snapshot() -> Dictionary:
	return {draft = draft.duplicate(true), worth = worth, deleted = deleted}


func restore(from: Dictionary) -> void:
	draft = from.draft.duplicate(true)
	worth = from.worth
	deleted = from.deleted
	touch()
