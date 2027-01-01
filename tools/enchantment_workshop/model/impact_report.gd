@tool
class_name ImpactReport
extends RefCounted

## What unsaved changes do to what can be made: which enchantments become possible or impossible
## on which essence, and who in town could no longer get what they ask for

enum Turn { GAINED, LOST, SHIFTED }

## Each line is {turn: Turn, text: String}, the worst first
var lines: Array[Dictionary] = []


static func compare(
	before: ContentStudy, after: ContentStudy, wishes: Array[TownWish]
) -> ImpactReport:
	var out := ImpactReport.new()
	for shape in after.shapes:
		out._compare_shape(shape, before, after)
	out._compare_wishes(before, after, wishes)
	# Sorting would mix up lines that matter the same, so each kind is taken in turn
	var sorted: Array[Dictionary] = []
	for turn: Turn in [Turn.LOST, Turn.GAINED, Turn.SHIFTED]:
		sorted.append_array(
			out.lines.filter(func(line: Dictionary) -> bool: return line.turn == turn)
		)
	out.lines = sorted
	return out


func losses() -> Array[Dictionary]:
	return lines.filter(func(line: Dictionary) -> bool: return line.turn == Turn.LOST)


func _compare_shape(shape: EnchantmentShape, before: ContentStudy, after: ContentStudy) -> void:
	var old := _by_id(before.shapes, shape.id) as EnchantmentShape
	if old == null:
		return
	var lost: PackedStringArray = []
	var gained: PackedStringArray = []
	var shifted: PackedStringArray = []
	for essence in after.essences:
		var old_essence := _by_id(before.essences, essence.id) as EssenceDefinition
		if old_essence == null:
			continue
		var was := before.working(old, old_essence).size()
		var now := after.working(shape, essence).size()
		var place := essence.display_name.to_lower()
		if was > 0 and now == 0:
			lost.append(place)
		elif was == 0 and now > 0:
			gained.append("%s (%s)" % [place, PlainWords.count(now, "reagent order")])
		elif was != now:
			shifted.append("%d reagent orders on %s, was %d" % [now, place, was])
	if not lost.is_empty():
		var text := "%s can’t be made on %s any more."
		_add(Turn.LOST, text % [shape.display_name, PlainWords.list(lost)])
	if not gained.is_empty():
		_add(
			Turn.GAINED, "%s can be made on %s now." % [shape.display_name, PlainWords.list(gained)]
		)
	if not shifted.is_empty():
		_add(Turn.SHIFTED, "%s: %s." % [shape.display_name, "; ".join(shifted)])


## People who ask for the same thing share a line
func _compare_wishes(before: ContentStudy, after: ContentStudy, wishes: Array[TownWish]) -> void:
	for turn: Turn in [Turn.LOST, Turn.GAINED]:
		var people: Dictionary[String, PackedStringArray] = {}
		for wish in wishes:
			var was: bool = before.wishes.get(wish.key(), false)
			var now: bool = after.wishes.get(wish.key(), false)
			if was == now or now != (turn == Turn.GAINED):
				continue
			var asked := wish.describe()
			var who: PackedStringArray = people.get(asked, PackedStringArray())
			if wish.who not in who:
				who.append(wish.who)
			people[asked] = who
		var text := "%s could no longer get %s."
		if turn == Turn.GAINED:
			text = "%s could get %s now."
		for asked in people:
			var what := PlainWords.list(asked.split(", "))
			_add(turn, PlainWords.sentence(text % [PlainWords.list(people[asked]), what]))


func _add(turn: Turn, text: String) -> void:
	lines.append({turn = turn, text = text})


static func _by_id(from: Array, id: StringName) -> Resource:
	for thing: Resource in from:
		if thing.get(&"id") == id:
			return thing
	return null
