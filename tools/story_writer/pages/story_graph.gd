@tool
class_name StoryGraph
extends RefCounted

## Lays out the world's cause and effect from left to right: quests, what they leave done for
## good or teach, and everything that waits for it

enum Kind { QUEST, MARK, LESSON, EFFECT, VISITORS }

const QUEST_SIZE := Vector2(280, 70)
const MARK_SIZE := Vector2(190, 44)
const EFFECT_SIZE := Vector2(390, 44)
const COLUMN_GAP := 90.0
const ROW_GAP := 12.0
const QUEST_GAP := 40.0
const MOST_NAMES := 4


## One box in the picture
class Box:
	extends RefCounted
	var kind: Kind
	var text: String
	var note: String
	var picture: Texture2D
	## What a click opens
	var target: Resource
	var area: Rect2
	var is_wrong := false


var boxes: Array[Box] = []
## Pairs of boxes, from cause to effect
var lines: Array[Array] = []

var _world: StoryWorld
var _quests: Dictionary[QuestDefinition, Box] = {}
var _marks: Dictionary[StringName, Box] = {}


func _init(world: StoryWorld) -> void:
	_world = world
	var y := 0.0
	for quest in world.town.quests:
		# The ones that wait for another quest are laid out after it
		if StoryMarks.setters(world, quest.needs_finished).is_empty():
			y = _add_quest(quest, 0.0, y) + QUEST_GAP
	for quest in world.town.quests:
		if not _quests.has(quest):
			y = _add_quest(quest, 0.0, y) + QUEST_GAP
	for mark in StoryMarks.all(world):
		if not _marks.has(mark):
			var x := QUEST_SIZE.x + COLUMN_GAP
			y = _add_mark(mark, null, x, y) + QUEST_GAP


func bounds() -> Rect2:
	var out := Rect2()
	for box in boxes:
		out = box.area if out.size == Vector2.ZERO else out.merge(box.area)
	return out


## Everything joined to a box, forwards and backwards, with the box itself
func joined_to(box: Box) -> Array[Box]:
	var out: Array[Box] = [box]
	for from: int in [0, 1]:
		var todo: Array[Box] = [box]
		while not todo.is_empty():
			var now: Box = todo.pop_back()
			for line in lines:
				if line[from] == now and line[1 - from] not in out:
					out.append(line[1 - from])
					todo.append(line[1 - from])
	return out


## Adds a quest and everything after it, and returns where the next can start
func _add_quest(quest: QuestDefinition, x: float, y: float) -> float:
	var box := _add_box(Kind.QUEST, StoryWorld.title_of(quest), quest, x, y, QUEST_SIZE)
	_quests[quest] = box
	box.picture = quest.person.face if quest.person != null else null
	box.note = quest.person.display_name if quest.person != null else "Nobody"
	if quest.is_draft:
		box.note += ", draft"
	var bottom := y
	var next := x + QUEST_SIZE.x + COLUMN_GAP
	for mark in StoryMarks.set_by(quest):
		if _marks.has(mark):
			lines.append([box, _marks[mark]])
		else:
			bottom = _add_mark(mark, box, next, bottom) + ROW_GAP
	for shape in _taught_by(quest):
		bottom = _add_lesson(shape, quest, next, bottom) + ROW_GAP
	return maxf(bottom - ROW_GAP, y + QUEST_SIZE.y)


func _add_mark(mark: StringName, from: Box, x: float, y: float) -> float:
	var box := _add_box(Kind.MARK, StoryMarks.words_of(mark), null, x, y, MARK_SIZE)
	_marks[mark] = box
	if from != null:
		lines.append([from, box])
		box.target = from.target
	else:
		box.is_wrong = true
		box.note = "No quest does this"
	var next := x + MARK_SIZE.x + COLUMN_GAP
	var bottom := y
	var visitors: Array[Resource] = []
	for effect in StoryMarks.effects(_world, mark):
		if effect.thing is VisitorNeed:
			visitors.append(effect.thing)
		elif effect.thing is QuestDefinition:
			var quest := effect.thing as QuestDefinition
			if not _quests.has(quest):
				bottom = _add_quest(quest, next, bottom) + ROW_GAP
			lines.append([box, _quests[quest]])
		else:
			lines.append([box, _add_effect(effect.describe(), effect.thing, next, bottom)])
			bottom += EFFECT_SIZE.y + ROW_GAP
	if not visitors.is_empty():
		lines.append([box, _add_visitors("can come to a stall", visitors, next, bottom)])
		bottom += EFFECT_SIZE.y + ROW_GAP
	return maxf(bottom - ROW_GAP, y + MARK_SIZE.y)


## An enchantment a quest teaches, and who asks for it
func _add_lesson(shape: EnchantmentShape, quest: QuestDefinition, x: float, y: float) -> float:
	var text := "Teaches %s" % shape.display_name
	var box := _add_box(Kind.LESSON, text, quest, x, y, MARK_SIZE)
	lines.append([_quests[quest], box])
	var askers: Array[Resource] = []
	for visitor in _world.visitors:
		if visitor.wanted != null and visitor.wanted.wish != null:
			if shape in visitor.wanted.wish.wanted:
				askers.append(visitor)
	if not askers.is_empty():
		var next := x + MARK_SIZE.x + COLUMN_GAP
		lines.append([box, _add_visitors("ask for it", askers, next, y)])
	return y + MARK_SIZE.y


func _add_effect(text: String, target: Resource, x: float, y: float) -> Box:
	var out := _add_box(Kind.EFFECT, text, target, x, y, EFFECT_SIZE)
	if target is MapPatch:
		out.picture = target.texture
	elif target is PlaceDefinition and target.keeper != null:
		out.picture = target.keeper.face
	return out


func _add_visitors(what: String, visitors: Array[Resource], x: float, y: float) -> Box:
	var names: PackedStringArray = []
	for visitor: VisitorNeed in visitors:
		var name := visitor.person.display_name if visitor.person != null else "Nobody"
		if name not in names:
			names.append(name)
	var text := ", ".join(names.slice(0, MOST_NAMES))
	if names.size() > MOST_NAMES:
		text += " and %d more" % (names.size() - MOST_NAMES)
	text += " " + what
	return _add_box(Kind.VISITORS, text, visitors[0], x, y, EFFECT_SIZE)


func _add_box(kind: Kind, text: String, target: Resource, x: float, y: float, size: Vector2) -> Box:
	var out := Box.new()
	out.kind = kind
	out.text = text
	out.target = target
	out.area = Rect2(Vector2(x, y), size)
	boxes.append(out)
	return out


func _taught_by(quest: QuestDefinition) -> Array[EnchantmentShape]:
	var out: Array[EnchantmentShape] = []
	for step in quest.steps:
		for choice in step.choices:
			if choice.teaches != null and choice.teaches not in out:
				out.append(choice.teaches)
	return out
