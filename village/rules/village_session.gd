class_name VillageSession
extends RefCounted

## One run of the village and the rules of it: who is in the shop and how long they will wait,
## taking work on or not, handing over, and what can be done once the shop is closed. The
## enchanting is in VillageWorkbench. It knows nothing about the screen, so tests and bots can play
## it too.

signal changed
signal visitor_came(visitor: ShopOrder)
signal visitor_left(visitor: ShopOrder)
signal said(visitor: ShopOrder, text: String)
## Something the player should be told
signal announced(text: String)

var village: VillageDefinition
var run: VillageRun
var bench: VillageWorkbench


func _init(new_village: VillageDefinition, new_run: VillageRun = null, luck: int = 0) -> void:
	village = new_village
	run = new_run
	if run == null:
		run = _new_run(luck if luck > 0 else randi_range(1, 99999))
		_start_day()
	bench = VillageWorkbench.new(village, run)
	bench.changed.connect(changed.emit)


# In the shop


func is_shop_open() -> bool:
	return run.stage == VillageRun.Stage.SHOP


## Lets time pass for everybody who is waiting. Somebody who waited too long leaves, and takes
## what they brought along.
func wait(seconds: float) -> void:
	if not is_shop_open():
		return
	for visitor: ShopOrder in run.inside.duplicate():
		visitor.patience -= seconds
		if visitor.patience <= 0.0:
			run.today.gave_up += 1
			if visitor == run.job:
				announced.emit(
					(
						"%s left and took the %s along."
						% [visitor.person_name, visitor.goods.display_name.to_lower()]
					)
				)
			_leave(visitor, village.gave_up_words)


func has_room() -> bool:
	return run.inside.size() < village.most_inside


## The next one comes in, if there is room
func let_in() -> void:
	if not is_shop_open() or run.queue.is_empty() or not has_room():
		return
	var visitor: ShopOrder = run.queue.pop_front()
	visitor.patience = village.patience_seconds
	run.inside.append(visitor)
	visitor_came.emit(visitor)
	changed.emit()


## How much longer they will wait, from 1 down to 0
func patience_left(visitor: ShopOrder) -> float:
	return clampf(visitor.patience / village.patience_seconds, 0.0, 1.0)


## What keeps the player from taking the work on, or nothing
func why_not(visitor: ShopOrder) -> String:
	if visitor == run.job:
		return "You’re doing this one."
	if run.job != null:
		return (
			"Finish %s’s %s first." % [run.job.person_name, run.job.goods.display_name.to_lower()]
		)
	if visitor != run.first_in_line():
		return "%s was here first." % run.first_in_line().person_name
	if not bench.has_item_for(visitor):
		return "You don’t have %s. The smith does." % visitor.goods.counted(1)
	return ""


## Takes the work on: the player gets what they brought. They start waiting all over again.
func take(visitor: ShopOrder) -> bool:
	if visitor not in run.inside or not why_not(visitor).is_empty():
		return false
	for rule in village.rules:
		if rule.is_broken_by(visitor):
			run.today.rules_broken += 1
			run.today.fines += rule.fine
	visitor.patience = village.patience_seconds
	visitor.is_taken = true
	said.emit(visitor, _one_of(village.taken_words))
	changed.emit()
	return true


## Says no. That can still be done after taking it on, as long as nothing is on the item.
func turn_away(visitor: ShopOrder) -> void:
	if visitor not in run.inside or visitor.is_finished():
		return
	run.today.turned_away += 1
	if not breaks_a_rule(visitor) and bench.has_item_for(visitor):
		run.today.missed += 1
	_leave(visitor, village.refused_words)


func breaks_a_rule(visitor: ShopOrder) -> bool:
	return village.rules.any(func(r: OrderRule) -> bool: return r.is_broken_by(visitor))


## Gives somebody the finished item. Returns whether it was theirs.
func hand_over(visitor: ShopOrder) -> bool:
	if run.job == null or not run.job.is_finished():
		return false
	if visitor != run.job:
		said.emit(visitor, "That isn’t mine.")
		return false
	run.gold += visitor.price
	run.today.earned += visitor.price
	run.today.handed_over += 1
	_leave(visitor, village.thanks_words)
	return true


# The end of the day, and the village


## The shop closes once everybody has been and gone
func can_close() -> bool:
	return is_shop_open() and run.queue.is_empty() and run.inside.is_empty()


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


## Without reagents or the gold for any, nothing could be done for anybody
func _is_stuck() -> bool:
	var add := func(sum: int, count: int) -> int: return sum + count
	var left: int = run.reagents.values().reduce(add, 0)
	var given: int = village.handout.values().reduce(add, 0)
	return run.gold < village.handout_below and left < given


func _leave(visitor: ShopOrder, words: PackedStringArray) -> void:
	run.inside.erase(visitor)
	said.emit(visitor, _one_of(words))
	visitor_left.emit(visitor)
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
	run.inside.clear()
	run.queue = VisitorMaker.new(village).make_day(run.day, run.luck, run.shapes)
