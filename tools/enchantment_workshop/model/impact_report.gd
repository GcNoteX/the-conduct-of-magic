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
	for wish in wishes:
		var was: bool = before.wishes.get(wish.key(), false)
		var now: bool = after.wishes.get(wish.key(), false)
		if was != now:
			var end := "can be made now" if now else "can’t be made any more"
			var ask := "%s (%s) asks for %s. That %s."
			out._add(now, ask % [wish.who, wish.where, wish.describe(), end])
	for shape in after.shapes:
		var old := _by_id(before.shapes, shape.id) as EnchantmentShape
		for essence in after.essences:
			var old_essence := _by_id(before.essences, essence.id) as EssenceDefinition
			if old == null or old_essence == null:
				continue
			out._compare_counts(
				"%s on %s" % [shape.display_name, essence.display_name.to_lower()],
				before.working(old, old_essence).size(),
				after.working(shape, essence).size()
			)
	out.lines.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool: return _rank(a.turn) < _rank(b.turn)
	)
	return out


func has_losses() -> bool:
	return lines.any(func(line: Dictionary) -> bool: return line.turn == Turn.LOST)


func _compare_counts(name: String, was: int, now: int) -> void:
	if was == now:
		return
	if was == 0:
		_add(true, "%s can be made now, with %s." % [name, _orders(now)])
	elif now == 0:
		_add(false, "%s can’t be made any more." % name)
	else:
		lines.append({turn = Turn.SHIFTED, text = "%s: %s, was %d." % [name, _orders(now), was]})


func _add(good: bool, text: String) -> void:
	lines.append({turn = Turn.GAINED if good else Turn.LOST, text = text})


static func _orders(count: int) -> String:
	return PlainWords.count(count, "order", "orders")


static func _rank(turn: Turn) -> int:
	return [1, 0, 2][turn]


static func _by_id(from: Array, id: StringName) -> Resource:
	for thing: Resource in from:
		if thing.get(&"id") == id:
			return thing
	return null
