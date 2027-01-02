class_name VillageSession
extends RefCounted

## One run of the village and the rules of it: who is at the counter, taking and refusing orders,
## handing over, and what can be done once the shop is closed. The enchanting is in
## VillageWorkbench. It knows nothing about the screen, so tests and bots can play it too.

signal changed
## Somebody came to the counter, or left it if `visitor` is null
signal visitor_changed
## Something the player should be told
signal announced(text: String)

## How many orders fit on the cord
const MOST_ORDERS := 6

var village: VillageDefinition
var run: VillageRun
## Who is at the counter: somebody new, or somebody collecting what they ordered
var visitor: ShopOrder
## What the visitor just said
var speech := ""
var bench: VillageWorkbench


func _init(new_village: VillageDefinition, new_run: VillageRun = null, luck: int = 0) -> void:
	village = new_village
	run = new_run
	if run == null:
		run = _new_run(luck if luck > 0 else randi_range(1, 99999))
		_start_day()
	bench = VillageWorkbench.new(village, run)
	bench.changed.connect(changed.emit)


# At the counter


func is_shop_open() -> bool:
	return run.stage == VillageRun.Stage.SHOP


## Lets in whoever is next: first people with something to collect, then somebody new
func call_next() -> void:
	if visitor != null or not is_shop_open():
		return
	for order in run.orders:
		if order.is_finished():
			visitor = order
			speech = _one_of(village.collecting_words)
			break
	if visitor == null and not run.queue.is_empty():
		visitor = run.queue[0]
		speech = visitor.words
	if visitor != null:
		visitor_changed.emit()
		changed.emit()


func is_collecting() -> bool:
	return visitor != null and visitor in run.orders


## Whether the visitor's order is on the counter, waiting for an answer
func is_deciding() -> bool:
	return visitor != null and not is_collecting()


func is_cord_full() -> bool:
	return run.orders.size() >= MOST_ORDERS


func take_order() -> void:
	if not is_deciding():
		return
	if is_cord_full():
		announced.emit("There’s no room on the cord. Finish something first.")
		return
	var order := visitor
	for rule in village.rules:
		if rule.is_broken_by(order):
			run.today.rules_broken += 1
			run.today.fines += rule.fine
	run.orders.append(order)
	run.queue.erase(order)
	_say_goodbye(village.taken_words)


func turn_away() -> void:
	if not is_deciding():
		return
	run.today.turned_away += 1
	if not breaks_a_rule(visitor):
		run.today.missed += 1
	run.queue.erase(visitor)
	_say_goodbye(village.refused_words)


func breaks_a_rule(order: ShopOrder) -> bool:
	return village.rules.any(func(r: OrderRule) -> bool: return r.is_broken_by(order))


## Hands a finished item over. Returns whether it was the right one.
func hand_over(order: ShopOrder) -> bool:
	if not is_collecting() or not order.is_finished():
		return false
	if order != visitor:
		speech = "That isn’t mine."
		changed.emit()
		return false
	run.gold += order.price
	run.today.earned += order.price
	run.today.handed_over += 1
	run.orders.erase(order)
	_say_goodbye(village.thanks_words)
	return true


# The end of the day, and the village


## The shop closes once nobody is waiting, whether or not every order is done
func can_close() -> bool:
	return is_shop_open() and visitor == null and run.queue.is_empty() and not _has_finished()


func close_shop() -> void:
	if not can_close():
		return
	run.stage = VillageRun.Stage.VILLAGE
	run.gold = maxi(run.gold - run.today.fines, 0)
	for place in village.places:
		var left: PackedInt32Array = []
		for line in place.stock:
			left.append(line.each_morning)
		run.stock[place.id] = left
	changed.emit()


func open_next_day() -> void:
	if is_shop_open():
		return
	run.day += 1
	_start_day()
	if _is_stuck():
		for reagent in village.handout:
			run.reagents[reagent.id] = bench.reagent_count(reagent) + village.handout[reagent]
		announced.emit("Your uncle left you a few reagents.")
	changed.emit()


func is_open(place: VillagePlace) -> bool:
	return place.is_open_on(run.day)


## Whether it has opened for the first time tonight
func is_new(place: VillagePlace) -> bool:
	return place.opens_on_day == run.day


func stock_left(place: VillagePlace, index: int) -> int:
	return run.stock[place.id][index]


func can_buy(place: VillagePlace, index: int) -> bool:
	return stock_left(place, index) > 0 and run.gold >= place.stock[index].price


func buy(place: VillagePlace, index: int) -> bool:
	if not can_buy(place, index):
		return false
	var goods := place.stock[index].goods
	run.gold -= place.stock[index].price
	run.stock[place.id][index] -= 1
	if goods.reagent != null:
		run.reagents[goods.reagent.id] = bench.reagent_count(goods.reagent) + 1
	else:
		run.items[goods.id] = bench.item_count(goods) + 1
	changed.emit()
	return true


func knows(shape: EnchantmentShape) -> bool:
	return shape in run.shapes


func learn(lesson: LessonDefinition) -> bool:
	if knows(lesson.shape) or run.gold < lesson.price:
		return false
	run.gold -= lesson.price
	run.shapes.append(lesson.shape)
	bench.set_up_again()
	announced.emit("You learned %s. People will start asking for it." % lesson.shape.display_name)
	changed.emit()
	return true


## Without reagents or the gold for any, no order could be done
func _is_stuck() -> bool:
	var add := func(sum: int, count: int) -> int: return sum + count
	var left: int = run.reagents.values().reduce(add, 0)
	var given: int = village.handout.values().reduce(add, 0)
	return run.gold < village.handout_below and left < given


func _has_finished() -> bool:
	return run.orders.any(func(o: ShopOrder) -> bool: return o.is_finished())


func _say_goodbye(words: PackedStringArray) -> void:
	speech = _one_of(words)
	visitor = null
	visitor_changed.emit()
	changed.emit()


func _one_of(words: PackedStringArray) -> String:
	return words[randi_range(0, words.size() - 1)] if not words.is_empty() else ""


func _new_run(luck: int) -> VillageRun:
	var out := VillageRun.new()
	out.gold = village.start_gold
	out.shapes = village.start_shapes.duplicate()
	for reagent in village.start_reagents:
		out.reagents[reagent.id] = village.start_reagents[reagent]
	out.luck = luck
	return out


func _start_day() -> void:
	run.stage = VillageRun.Stage.SHOP
	run.today = DayNotes.new()
	run.queue = VisitorMaker.new(village).make_day(run.day, run.luck, run.shapes)
