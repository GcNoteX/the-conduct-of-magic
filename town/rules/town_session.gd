@tool
class_name TownSession
extends RefCounted

## One run of the town prototype and the rules of it: time, shops, the bag and enchanting here,
## walking and resting in TownTravel, quests in QuestLog, selling in StallSession. It knows
## nothing about the screen, so tests and bots can play it too.

signal changed
## Something the player should be told
signal announced(text: String)
signal morning_came

## How close the player has to be to do something at a spot
const REACH := 40.0
## How far from somebody the player stops, so they stand side by side
const BESIDE := 32.0

var town: TownDefinition
var run: TownRun
var travel: TownTravel
var quests: QuestLog
## Boards of items the player started on, so half-drawn work is still there later
var _boards: Dictionary[CarriedGoods, EnchantingBoard] = {}


func _init(new_town: TownDefinition, new_run: TownRun = null, luck: int = 0) -> void:
	town = new_town
	run = new_run if new_run != null else _new_run(luck if luck > 0 else randi_range(1, 99999))
	travel = TownTravel.new(run, town.terrain)
	travel.time_passed.connect(advance)
	travel.changed.connect(changed.emit)
	quests = QuestLog.new(town, run)
	quests.changed.connect(changed.emit)
	quests.moved_on.connect(_on_moved_on)
	if new_run == null:
		_restock()


func day() -> int:
	return TownClock.day_of(run.minutes)


## Lets time pass, with new mornings along the way
func advance(minutes: float) -> void:
	var end := run.minutes + minutes
	while run.minutes < end:
		var morning := TownClock.next_morning(run.minutes)
		run.minutes = minf(end, morning)
		if run.minutes >= morning:
			_restock()
			morning_came.emit()
	changed.emit()


# Where the player is


func is_at(point: Vector2) -> bool:
	return run.position.distance_to(point) <= REACH


## The way to a spot, or null if there is none. It stops just short of a person, on the side the
## player comes from.
func route_to(spot: MapSpot) -> TownRoute:
	var out := travel.plan_route(spot.position)
	if out != null and spot is QuestDefinition:
		out = out.cut_short(BESIDE)
	return out


## The way to a point on the ground. A point right at somebody's feet means beside them.
func route_to_ground(point: Vector2) -> TownRoute:
	for quest in quest_people():
		if quest.position.distance_to(point) < BESIDE and not is_at(quest.position):
			return route_to(quest)
	return travel.plan_route(point)


## The places that are there by now
func places() -> Array[PlaceDefinition]:
	return town.places.filter(_is_there)


func quest_people() -> Array[QuestDefinition]:
	return town.live_quests().filter(_is_there)


## The place the player is standing at, or null
func place_here() -> PlaceDefinition:
	for place in places():
		if is_at(place.position):
			return place
	return null


func has_bed_here() -> bool:
	var place := place_here()
	return place != null and place.has_beds


# Shops


func stock_left(place: PlaceDefinition, index: int) -> int:
	return run.stock[place.id][index]


func can_buy(place: PlaceDefinition, index: int) -> bool:
	var line := place.stock[index]
	return (
		stock_left(place, index) > 0 and run.gold >= line.price and run.bag.has_room_for(line.goods)
	)


func buy(place: PlaceDefinition, index: int) -> void:
	if not can_buy(place, index):
		return
	var line := place.stock[index]
	run.stock[place.id][index] -= 1
	_pay(line.price)
	run.bag.add(line.goods)
	changed.emit()


func knows(shape: EnchantmentShape) -> bool:
	return shape in run.shapes


func learn(lesson: LessonDefinition) -> void:
	if knows(lesson.shape) or run.gold < lesson.price:
		return
	_pay(lesson.price)
	run.shapes.append(lesson.shape)
	_boards.clear()
	announced.emit("You learned %s." % lesson.shape.display_name)
	changed.emit()


func buy_house(place: PlaceDefinition) -> void:
	if run.gold < place.house_price or has_house():
		return
	_pay(place.house_price)
	run.house_bought_at = run.minutes
	changed.emit()


func has_house() -> bool:
	return run.house_bought_at > 0.0


# The bag and enchanting


func throw_away(carried: CarriedGoods) -> void:
	run.bag.contents.erase(carried)
	_boards.erase(carried)
	changed.emit()


## The reagents that can go into an item: what's in the bag, and what is in the item already
func reagents_for(carried: CarriedGoods) -> Dictionary[ReagentDefinition, int]:
	var out := run.bag.reagents()
	if carried.design != null:
		var used := carried.design.cost()
		for reagent in used:
			out[reagent] = out.get(reagent, 0) + used[reagent]
	return out


## The board for an item, with anything already drawn on it
func board_for(carried: CarriedGoods) -> EnchantingBoard:
	if not _boards.has(carried):
		_boards[carried] = EnchantingBoard.new(carried.goods.essence, run.shapes.duplicate())
		if carried.draft != null:
			carried.draft.lay_on(_boards[carried])
		elif carried.design != null:
			_boards[carried].reopen(carried.design)
		_boards[carried].changed.connect(_note_draft.bind(carried))
	var board := _boards[carried]
	# Reagents may have gone into something else since
	var have := reagents_for(carried)
	for i in range(board.reagents.size() - 1, -1, -1):
		var needed := EnchantingDesign.count(board.reagents)
		if needed[board.reagents[i]] > have.get(board.reagents[i], 0):
			board.take_out(i)
	return board


## Puts a design on an item, in place of any it had. Reagents already in it don't have to be paid
## for again, and any the new design leaves out are lost.
func enchant(carried: CarriedGoods, design: EnchantingDesign) -> void:
	var cost := design.cost()
	if carried.design != null:
		var used := carried.design.cost()
		for reagent in cost:
			cost[reagent] = maxi(cost[reagent] - used.get(reagent, 0), 0)
	run.bag.take_reagents(cost)
	carried.design = design
	carried.draft = null
	_boards.erase(carried)
	var is_same := func(d: EnchantingDesign) -> bool: return d.same_result(design)
	if not run.designs.any(is_same):
		run.designs.append(design)
	changed.emit()


## Keeps what is half drawn on an item with the item, so it's saved like everything else
func _note_draft(carried: CarriedGoods) -> void:
	if _boards.has(carried):
		carried.draft = EnchantingDraft.of(_boards[carried])


func _new_run(luck: int) -> TownRun:
	var out := TownRun.new()
	out.gold = town.start_gold
	out.position = town.start
	out.shapes = town.start_shapes.duplicate()
	out.luck = luck
	return out


func _is_there(spot: MapSpot) -> bool:
	return spot.is_there(run.finished)


func _pay(price: int) -> void:
	run.gold -= price
	run.spent += price


func _restock() -> void:
	for place in town.places:
		var counts: PackedInt32Array = []
		for line in place.stock:
			counts.append(line.each_morning)
		run.stock[place.id] = counts


func _on_moved_on(_quest: QuestDefinition, choice: QuestChoice) -> void:
	if not choice.marks.is_empty():
		travel.paths.refresh(run.finished)
	if choice.teaches != null:
		# Boards opened earlier don't have the new enchantment to draw. They're set up again from
		# the drafts.
		_boards.clear()
