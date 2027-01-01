@tool
class_name QuestLog
extends RefCounted

## How far the player is in each quest, and what answering a step does to the run

signal changed
signal moved_on(quest: QuestDefinition, choice: QuestChoice)

var town: TownDefinition
var run: TownRun


func _init(new_town: TownDefinition, new_run: TownRun) -> void:
	town = new_town
	run = new_run


func has_met(quest: QuestDefinition) -> bool:
	return run.quest_answers.has(quest.id)


func meet(quest: QuestDefinition) -> void:
	if not has_met(quest):
		run.quest_answers[quest.id] = PackedInt32Array()
		changed.emit()


## The step the player is on, or null once the quest is done
func step_of(quest: QuestDefinition) -> QuestStep:
	var number := _answers(quest).size()
	return quest.steps[number] if number < quest.steps.size() else null


func is_done(quest: QuestDefinition) -> bool:
	return step_of(quest) == null


## Everything the player has answered in a quest so far, in order
func choices_made(quest: QuestDefinition) -> Array[QuestChoice]:
	var out: Array[QuestChoice] = []
	var answers := _answers(quest)
	for i in answers.size():
		out.append(quest.steps[i].choices[answers[i]])
	return out


func met_quests() -> Array[QuestDefinition]:
	return town.live_quests().filter(has_met)


func done_count() -> int:
	return town.live_quests().filter(is_done).size()


## The quest to gossip about: the first one the player hasn't come across
func next_unmet() -> QuestDefinition:
	for quest in town.live_quests():
		if not has_met(quest):
			return quest
	return null


## What would be handed over for an answer, or null if the player doesn't have it. The least
## valuable thing that will do, so nothing better is lost.
func thing_for(choice: QuestChoice) -> CarriedGoods:
	var best: CarriedGoods = null
	for carried in run.bag.contents:
		if choice.wanted.is_met_by(carried):
			if best == null or town.worth_of(carried) < town.worth_of(best):
				best = carried
	if best != null and best.design == null:
		return best if run.bag.count_of(best.goods) >= choice.wanted.count else null
	return best


func can_choose(choice: QuestChoice) -> bool:
	return choice.wanted == null or thing_for(choice) != null


## Whether the player can answer the step they're on
func is_ready(quest: QuestDefinition) -> bool:
	var step := step_of(quest)
	return step != null and step.choices.any(can_choose)


func choose(quest: QuestDefinition, choice: QuestChoice) -> void:
	var step := step_of(quest)
	if step == null or choice not in step.choices or not can_choose(choice):
		return
	if choice.wanted != null:
		var thing := thing_for(choice)
		if thing.design == null:
			run.bag.take(thing.goods, choice.wanted.count)
		else:
			run.bag.contents.erase(thing)
	run.gold += choice.pay
	run.earned += choice.pay
	run.finished.append_array(choice.marks)
	if choice.teaches != null and choice.teaches not in run.shapes:
		run.shapes.append(choice.teaches)
	var answers := _answers(quest)
	answers.append(step.choices.find(choice))
	run.quest_answers[quest.id] = answers
	moved_on.emit(quest, choice)
	changed.emit()


func _answers(quest: QuestDefinition) -> PackedInt32Array:
	return run.quest_answers.get(quest.id, PackedInt32Array())
