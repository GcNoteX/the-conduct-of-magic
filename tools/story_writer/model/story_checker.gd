@tool
class_name StoryChecker
extends RefCounted

## Reads through the whole story and lists what is missing, wrong or can't happen, the most
## serious first. To add a check, add it to the function for the thing it's about.

const BREAKS := StoryProblem.Kind.BREAKS
const LOOK := StoryProblem.Kind.LOOK
const NOTE := StoryProblem.Kind.NOTE
## Two people closer together than this stand on top of each other on the map
const TOO_CLOSE := 45.0
## Longest words on a button in a quest's panel, in pixels
const WIDEST_BUTTON := StoryTextFit.PANEL_WORDS_WIDTH
const WIDEST_SLIP_BUTTON := 330.0

var world: StoryWorld
var recipes: StoryRecipes
var reach: StoryReach

var _found: Array[StoryProblem] = []
## Whose turn it is, for `_add`
var _home: Resource


func _init(new_world: StoryWorld) -> void:
	world = new_world
	recipes = StoryRecipes.new(world)
	reach = StoryReach.new(world)


func check() -> Array[StoryProblem]:
	_found.clear()
	reach.refresh(world)
	_check_ids()
	for quest in world.town.quests:
		_home = quest
		_check_quest(quest)
	for visitor in world.visitors:
		_home = visitor
		_check_visitor(visitor)
	for person in world.people:
		_home = person
		_check_person(person)
	for place in world.town.places:
		_home = place
		_check_place(place)
	for stall in world.town.stalls:
		_home = stall
		_check_spot(stall, stall.display_name)
	for patch in world.town.patches:
		_home = patch
		_check_patch(patch)
	for area in world.town.terrain.areas:
		_home = area
		_check_mark(area, &"needs_finished")
	_found.append_array(StoryShopChecker.new(world, recipes).check())
	var out: Array[StoryProblem] = []
	for is_serious: bool in [true, false]:
		out.append_array(
			_found.filter(func(p: StoryProblem) -> bool: return p.is_serious() == is_serious)
		)
	return out


func _check_quest(quest: QuestDefinition) -> void:
	_need_words(quest, &"title", "It has no name.", BREAKS)
	_need_words(quest, &"rumour", "Nobody in town has a rumour about it.", LOOK)
	if StoryTextFit.width_of(quest.title, CandlelitStyles.INK_HEADING_LABEL) > WIDEST_BUTTON:
		_add(LOOK, "The name is too long for one line.", quest, &"title")
	if quest.person == null:
		_add(BREAKS, "Nobody is in it. Pick a person.", quest, &"person")
	_check_spot(quest, quest.title)
	for other in world.town.quests:
		if other != quest and other.position.distance_to(quest.position) < TOO_CLOSE:
			var words := "It stands on top of “%s” on the map."
			_add(LOOK, words % StoryWorld.title_of(other), quest, &"position")
	if quest.steps.is_empty():
		_add(BREAKS, "It has no steps.", quest, &"steps")
		return
	for i in quest.steps.size():
		_check_step(quest, i)
	_check_endings(quest)


## An ending may well change nothing, so this is only said
func _check_endings(quest: QuestDefinition) -> void:
	var endings: Array[QuestChoice] = quest.steps.back().choices
	for i in endings.size():
		if endings[i].marks.is_empty() and endings[i].teaches == null:
			var text := "This ending changes nothing in the world."
			if endings.size() > 1:
				text = "Ending %d changes nothing in the world." % (i + 1)
			_add(NOTE, text, endings[i], &"marks")


func _check_step(quest: QuestDefinition, index: int) -> void:
	var step := quest.steps[index]
	var name := "Step %d" % (index + 1)
	_need_words(step, &"words", "%s has no words." % name, BREAKS)
	_need_words(step, &"task", "%s says nothing in the player’s list." % name, LOOK)
	if step.choices.is_empty():
		_add(BREAKS, "%s has no answers, so the player is stuck there." % name, step, &"choices")
	if StoryTextFit.step_height(quest, step) > StoryTextFit.MOST_PANEL_HEIGHT:
		_add(LOOK, "%s is too long to fit on the screen." % name, step, &"words")
	for choice in step.choices:
		_check_choice(quest, index, choice)


func _check_choice(quest: QuestDefinition, index: int, choice: QuestChoice) -> void:
	var step := quest.steps[index]
	var name := "Step %d" % (index + 1)
	if step.choices.size() > 1:
		name += ", answer %d" % (step.choices.find(choice) + 1)
	_need_words(choice, &"label", "%s: the button is empty." % name, BREAKS)
	_need_words(choice, &"thanks", "%s: nobody says anything afterwards." % name, LOOK)
	var widest := WIDEST_BUTTON if choice.wanted == null else WIDEST_SLIP_BUTTON
	if StoryTextFit.width_of(choice.label, CandlelitStyles.GOLD_BUTTON) > widest:
		_add(LOOK, "%s: the words on the button are too long." % name, choice, &"label")
	if StoryTextFit.outcome_height(quest, choice) > StoryTextFit.MOST_PANEL_HEIGHT:
		_add(LOOK, "%s: what comes after is too long to fit." % name, choice, &"news")
	if choice.wanted != null:
		var problem := recipes.problem_with(choice.wanted)
		if problem.is_empty():
			problem = _learned_too_late(quest, index, choice.wanted)
		if not problem.is_empty():
			_add(BREAKS, "%s: %s" % [name, problem], choice, &"wanted")
	if not choice.marks.is_empty() and choice.news.is_empty():
		_add(LOOK, "%s: the player isn’t told what changed." % name, choice, &"news")
	for mark in choice.marks:
		if StoryMarks.effects(world, mark).is_empty():
			var words := "%s: “%s” is done, but nothing in the world waits for it."
			_add(LOOK, words % [name, StoryMarks.words_of(mark)], choice, &"marks")


## An enchantment that only comes from this quest, at this step or later, can't be asked for here
func _learned_too_late(quest: QuestDefinition, index: int, wanted: WantedGoods) -> String:
	if wanted.wish == null:
		return ""
	for shape in wanted.wish.wanted:
		if shape in world.town.start_shapes or recipes.teachers(shape) != [quest]:
			continue
		var is_earlier := quest.steps.slice(0, index).any(
			func(s: QuestStep) -> bool:
				return s.choices.any(func(c: QuestChoice) -> bool: return c.teaches == shape)
		)
		if not is_earlier:
			return "%s is only learned later in this quest." % shape.display_name
	return ""


func _check_visitor(visitor: VisitorNeed) -> void:
	_need_words(visitor, &"words", "The visitor has no words.", BREAKS)
	_need_words(visitor, &"hint", "Nothing to say when offered the wrong thing.", LOOK)
	_need_words(visitor, &"thanks", "Nothing to say on buying something.", LOOK)
	if visitor.person == null:
		_add(BREAKS, "Nobody is there. Pick a person.", visitor, &"person")
	elif visitor.person.figure == null:
		var words := "%s has no picture for standing at the stall."
		_add(BREAKS, words % visitor.person.display_name, visitor, &"person")
	if StoryTextFit.stall_height(visitor, visitor.words) > StoryTextFit.STALL_HEIGHT:
		_add(LOOK, "The words are too long for the stall.", visitor, &"words")
	if visitor.wanted == null or visitor.wanted.wish == null:
		_add(BREAKS, "They don’t ask for an enchantment.", visitor, &"wanted")
	else:
		var problem := recipes.problem_with(visitor.wanted)
		if not problem.is_empty():
			_add(BREAKS, problem, visitor, &"wanted")
	if visitor.parts == 0:
		_add(LOOK, "They never come: no time of day is picked.", visitor, &"parts")
	if world.stalls_of(visitor).is_empty():
		_add(LOOK, "They never come: no stall is picked.", visitor, &"stalls")
	_check_mark(visitor, &"needs_finished")


func _check_person(person: PersonDefinition) -> void:
	_need_words(person, &"display_name", "Somebody has no name.", BREAKS)
	var uses := world.uses_of(person)
	if uses.is_empty():
		return
	_need_words(person, &"calling", "Nothing says what they do.", LOOK)
	var is_in_panel := uses.any(func(u: Resource) -> bool: return u is not VisitorNeed)
	var is_on_map := uses.any(func(u: Resource) -> bool: return u is QuestDefinition)
	if is_in_panel and person.portrait == null:
		_add(BREAKS, "No portrait for talking.", person, &"portrait")
	if is_on_map and person.face == null:
		_add(BREAKS, "No face for the map.", person, &"face")


func _check_place(place: PlaceDefinition) -> void:
	_need_words(place, &"display_name", "The place has no name.", BREAKS)
	if place.keeper == null:
		_add(BREAKS, "Nobody keeps it. Pick a person.", place, &"keeper")
	_check_spot(place, place.display_name)


## Whether the player can ever get somewhere
func _check_spot(spot: MapSpot, _title: String) -> void:
	_check_mark(spot, &"needs_finished")
	var at_first: Array[StringName] = []
	if spot.needs_finished != &"":
		at_first.append(spot.needs_finished)
	if reach.can_walk_to(spot.position, at_first):
		return
	if reach.can_walk_to(spot.position, reach.marks):
		var words := "Nobody can walk there until something else is done."
		_add(LOOK, words, spot, &"position")
	elif reach.is_blocked(spot.position, reach.marks):
		_add(BREAKS, "Nobody can walk there: the ground is blocked.", spot, &"position")
	else:
		_add(BREAKS, "There’s no way to walk there.", spot, &"position")


func _check_patch(patch: MapPatch) -> void:
	if patch.texture == null:
		_add(BREAKS, "A picture on the map is missing.", patch, &"texture")
	var map := Rect2(Vector2.ZERO, world.town.terrain.size)
	if not map.intersects(patch.area):
		_add(LOOK, "The picture lies outside the map.", patch, &"area")
	if patch.from_finished != &"" and patch.from_finished == patch.until_finished:
		_add(LOOK, "It comes and goes with the same thing, so it’s never seen.", patch, &"area")
	_check_mark(patch, &"from_finished")
	_check_mark(patch, &"until_finished")


## Whether what something waits for can happen
func _check_mark(thing: Resource, property: StringName) -> void:
	var mark: StringName = thing.get(property)
	if mark == &"":
		return
	var name := StoryMarks.words_of(mark)
	if StoryMarks.setters(world, mark).is_empty():
		_add(BREAKS, "Waits for “%s”, and no quest does that." % name, thing, property)
	elif not reach.can_appear(mark):
		_add(BREAKS, "Waits for “%s”, and that can never happen." % name, thing, property)
	elif mark in reach.draft_marks:
		_add(LOOK, "Waits for “%s”, which only a draft does." % name, thing, property)


func _check_ids() -> void:
	var lists: Array[Array] = [world.spots(), world.visitors, world.people, world.goods]
	for list in lists:
		var seen: Dictionary[StringName, Resource] = {}
		for thing: Resource in list:
			_home = thing
			var id: StringName = thing.get(&"id")
			if id == &"":
				_add(BREAKS, "It has no id.", thing, &"id")
			elif seen.has(id):
				var words := "It has the same id as “%s”: %s."
				_add(BREAKS, words % [StoryWorld.title_of(seen[id]), id], thing, &"id")
			seen[id] = thing


func _need_words(thing: Resource, property: StringName, text: String, kind: int) -> void:
	if String(thing.get(property)).strip_edges().is_empty():
		_add(kind, text, thing, property)


func _add(kind: StoryProblem.Kind, text: String, thing: Resource, property: StringName) -> void:
	_found.append(StoryProblem.new(kind, text, _home, thing, property))
