class_name TownSaveFit
extends RefCounted

## Makes a loaded run fit the town as it is now. Quests, shops and the map can all be edited
## after a save was made, and nothing in the run may point at something that is gone.


## Changes `run` in place. Returns what the player should be told.
static func fit(run: TownRun, town: TownDefinition) -> PackedStringArray:
	var notes: PackedStringArray = []
	if run.bag == null:
		run.bag = TownBag.new()
	_fit_quests(run, town, notes)
	_fit_stock(run, town)
	_fit_designs(run)
	_fit_requests(run, town)
	if not TownPaths.new(town.terrain, run.finished).can_stand(run.position):
		run.position = town.start
	return notes


## A quest keeps the answers to the steps it still has. An answer that was taken out of a step
## becomes the last one left, so the quest doesn't go back and pay out twice.
static func _fit_quests(run: TownRun, town: TownDefinition, notes: PackedStringArray) -> void:
	var quests: Dictionary[StringName, QuestDefinition] = {}
	for quest in town.quests:
		quests[quest.id] = quest
	for id: StringName in run.quest_answers.keys():
		if not quests.has(id):
			run.quest_answers.erase(id)
			notes.append("A quest you’d come across isn’t in the game any more (%s)." % id)
			continue
		var steps := quests[id].steps
		var answers := run.quest_answers[id].slice(0, steps.size())
		for i in answers.size():
			if steps[i].choices.is_empty():
				answers.resize(i)
				break
			answers[i] = clampi(answers[i], 0, steps[i].choices.size() - 1)
		run.quest_answers[id] = answers


## A place that sells a different number of things now starts the day again with full shelves
static func _fit_stock(run: TownRun, town: TownDefinition) -> void:
	for place in town.places:
		if run.stock.get(place.id, PackedInt32Array()).size() == place.stock.size():
			continue
		var counts: PackedInt32Array = []
		for line in place.stock:
			counts.append(line.each_morning)
		run.stock[place.id] = counts


## An item whose every enchantment is gone is a plain item again
static func _fit_designs(run: TownRun) -> void:
	for carried in run.bag.contents:
		if carried.design != null and carried.design.placed.is_empty():
			carried.design = null
	run.designs = run.designs.filter(
		func(d: EnchantingDesign) -> bool: return not d.placed.is_empty()
	)


static func _fit_requests(run: TownRun, town: TownDefinition) -> void:
	run.requests = run.requests.filter(
		func(r: StallRequest) -> bool: return r.spot in town.stalls and r.need.person != null
	)
