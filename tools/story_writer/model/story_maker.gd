@tool
class_name StoryMaker
extends RefCounted

## Adds, copies and deletes quests, steps, choices, visitors, people and map pictures. Each is one
## thing to undo. New things get an id of their own, which stays the same from then on.

const NEW_PICTURE_SIZE := 180.0

var document: StoryDocument


func _init(new_document: StoryDocument) -> void:
	document = new_document


## A quest with one empty step, marked as a draft
func add_quest(title: String, position: Vector2) -> QuestDefinition:
	var out := QuestDefinition.new()
	out.title = title
	out.is_draft = true
	out.position = position
	out.steps = [_new_step()]
	name_file(out, StoryFiles.QUESTS, title, "quest")
	document.insert(document.world.town, &"quests", out, -1, "New quest")
	return out


func copy_quest(quest: QuestDefinition) -> QuestDefinition:
	var out := copy_of(quest) as QuestDefinition
	out.title = "%s (copy)" % quest.title
	out.is_draft = true
	out.position = quest.position + Vector2(60, 0)
	name_file(out, StoryFiles.QUESTS, String(quest.id), "quest")
	var at := document.world.town.quests.find(quest) + 1
	document.insert(document.world.town, &"quests", out, at, "Copy quest")
	return out


func delete_quest(quest: QuestDefinition) -> void:
	document.remove(document.world.town, &"quests", quest, "Delete quest")


func add_step(quest: QuestDefinition, at: int = -1) -> QuestStep:
	var out := _new_step()
	document.insert(quest, &"steps", out, at, "New step")
	return out


func copy_step(quest: QuestDefinition, step: QuestStep) -> QuestStep:
	var out := copy_of(step) as QuestStep
	document.insert(quest, &"steps", out, quest.steps.find(step) + 1, "Copy step")
	return out


func add_choice(step: QuestStep) -> QuestChoice:
	var out := QuestChoice.new()
	document.insert(step, &"choices", out, -1, "New answer")
	return out


func copy_choice(step: QuestStep, choice: QuestChoice) -> QuestChoice:
	var out := copy_of(choice) as QuestChoice
	document.insert(step, &"choices", out, step.choices.find(choice) + 1, "Copy answer")
	return out


func add_visitor(person: PersonDefinition, stalls: Array[StallSpot]) -> VisitorNeed:
	var out := VisitorNeed.new()
	out.person = person
	out.wanted = WantedGoods.new()
	out.wanted.wish = EnchantingWish.new()
	_add_visitor(out, String(person.id) if person != null else "visitor", stalls, "New visitor")
	return out


func copy_visitor(visitor: VisitorNeed) -> VisitorNeed:
	var out := copy_of(visitor) as VisitorNeed
	_add_visitor(out, String(visitor.id), document.world.stalls_of(visitor), "Copy visitor")
	return out


func delete_visitor(visitor: VisitorNeed) -> void:
	document.begin("Delete visitor")
	for stall in document.world.stalls_of(visitor):
		document.remove(stall, &"visitors", visitor)
	document.remove(document.world, &"visitors", visitor)
	document.end()


## Whether somebody comes to a stall
func set_at_stall(visitor: VisitorNeed, stall: StallSpot, is_there: bool) -> void:
	if is_there and visitor not in stall.visitors:
		document.insert(stall, &"visitors", visitor, -1, "Stall")
	elif not is_there:
		document.remove(stall, &"visitors", visitor, "Stall")


func add_person(display_name: String) -> PersonDefinition:
	var out := PersonDefinition.new()
	out.display_name = display_name
	name_file(out, StoryFiles.PEOPLE, display_name, "person")
	document.insert(document.world, &"people", out, -1, "New person")
	return out


## Only somebody nothing uses can be deleted. Returns whether they were.
func delete_person(person: PersonDefinition) -> bool:
	if not document.world.uses_of(person).is_empty():
		return false
	document.remove(document.world, &"people", person, "Delete person")
	return true


## A picture on the map that waits for a mark, or is there until then
func add_patch(texture: Texture2D, at: Vector2, mark: StringName, is_until: bool) -> MapPatch:
	var out := MapPatch.new()
	out.texture = texture
	var size := Vector2.ONE * NEW_PICTURE_SIZE
	if texture != null:
		var real := texture.get_size()
		size = real * (NEW_PICTURE_SIZE / maxf(real.x, real.y))
	out.area = Rect2((at - size / 2.0).round(), size.round())
	out.set(&"until_finished" if is_until else &"from_finished", mark)
	out.display_name = _spare_name(StoryWorld.title_of(out))
	document.insert(document.world.town, &"patches", out, -1, "New picture")
	return out


## Gives something new its id and the file it will be saved to
func name_file(thing: Resource, kind: String, words: String, fallback: String) -> void:
	var id := free_id(words, fallback)
	thing.set(&"id", id)
	thing.set_path_cache(document.files.free_path(kind, id, document.world.paths()))


## An id made of some words that nothing else has
func free_id(words: String, fallback: String) -> StringName:
	var base := StoryMarks.id_from(words)
	if base == &"":
		base = StringName(fallback)
	var ids: Array[StringName] = []
	for file in document.world.files():
		if &"id" in file:
			ids.append(file.get(&"id"))
	for place in document.world.town.places:
		ids.append(place.id)
	var id := base
	var number := 2
	while id in ids:
		id = StringName("%s_%d" % [base, number])
		number += 1
	return id


## A copy with copies of everything that belongs to it, pointing to the same people and goods.
## With `keep_ids` it can take the place of the first one without other lines in the file changing.
static func copy_of(thing: Resource, keep_ids: bool = false) -> Resource:
	var out: Resource = (thing.get_script() as GDScript).new()
	if keep_ids:
		out.resource_scene_unique_id = thing.resource_scene_unique_id
	for property in StorySnapshot.stored_properties(thing):
		var value: Variant = thing.get(property)
		if value is Array or value is Dictionary:
			value = value.duplicate()
		if value is Array:
			for i: int in value.size():
				value[i] = _inner_copy(value[i], keep_ids)
		out.set(property, _inner_copy(value, keep_ids))
	return out


static func _inner_copy(value: Variant, keep_ids: bool) -> Variant:
	if value is Resource and value.is_built_in():
		return copy_of(value, keep_ids)
	return value


func _add_visitor(
	visitor: VisitorNeed, base: String, stalls: Array[StallSpot], name: String
) -> void:
	name_file(visitor, StoryFiles.VISITORS, base, "visitor")
	document.begin(name)
	document.insert(document.world, &"visitors", visitor)
	for stall in stalls:
		document.insert(stall, &"visitors", visitor)
	document.end()


## Nothing if no other picture goes by this name, or else the name with a number
func _spare_name(title: String) -> String:
	var taken := document.world.town.patches.map(StoryWorld.title_of)
	var out := title
	var number := 2
	while out in taken:
		out = "%s %d" % [title, number]
		number += 1
	return out if out != title else ""


func _new_step() -> QuestStep:
	var out := QuestStep.new()
	out.choices = [QuestChoice.new()]
	return out
