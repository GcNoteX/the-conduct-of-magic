class_name TownBot
extends RefCounted

## Plays the town prototype by the rules, one request at a time, picking whichever pays best for
## the time it takes. Used to check that a run can be won, and about how long that takes.

## Minutes of game time a person would spend drawing one design
const DRAWING_MINUTES := 20.0
const TIRED := 25.0

var session: TownSession
var log: PackedStringArray = []
var _designs: Dictionary[RequestDefinition, EnchantingDesign] = {}
var _house: PlaceDefinition


func _init(new_session: TownSession) -> void:
	session = new_session
	for place in session.town.places:
		if place.house_price > 0:
			_house = place


## Plays until the house is bought or the days run out. Returns whether it was bought.
func play(days: int) -> bool:
	while session.day() <= days:
		if session.run.gold >= _house.house_price:
			if _go(_house.position):
				session.buy_house(_house)
				return true
		elif not _learn_something() and not _do_best_job():
			_sleep_until_morning()
	return false


## The reagents and drawing for a request, or null if it can't be made with what the bot knows
func design_for(definition: RequestDefinition) -> EnchantingDesign:
	if definition.wish == null or not definition.wish.wanted.all(session.knows):
		return null
	if not _designs.has(definition):
		var essence := definition.goods.essence
		_designs[definition] = DesignSolver.solve(
			essence, definition.wish, _reagents(["ruby", "sapphire"])
		)
		if _designs[definition] == null:
			_designs[definition] = DesignSolver.solve(
				essence, definition.wish, _reagents(["ruby", "sapphire", "moonstone", "amber"])
			)
	return _designs[definition]


func _reagents(ids: Array[String]) -> Dictionary[ReagentDefinition, int]:
	var out: Dictionary[ReagentDefinition, int] = {}
	for place in session.town.places:
		for line in place.stock:
			if line.goods.reagent != null and String(line.goods.id) in ids:
				out[line.goods.reagent] = 3
	return out


func _learn_something() -> bool:
	for place in session.town.places:
		for lesson in place.lessons:
			if not session.knows(lesson.shape) and session.run.gold >= lesson.price + 50:
				if _go(place.position):
					session.learn(lesson)
					log.append("%s learn %s" % [_when(), lesson.shape.display_name])
					return true
	return false


func _do_best_job() -> bool:
	var best: TownRequest = null
	var best_plan: Array[Array] = []
	var best_rate := 0.0
	for request in session.run.requests:
		var definition := request.definition
		if definition.wish != null and design_for(definition) == null:
			continue
		var plan := _shopping_for(definition)
		var cost := 0
		var time := DRAWING_MINUTES if definition.wish != null else 0.0
		var at := session.run.position
		for step in plan:
			if step.is_empty():
				cost = 99999
				break
			var place: PlaceDefinition = step[0]
			cost += place.stock[step[1]].price
			time += session.travel.paths.route(at, place.position).total_minutes()
			at = place.position
		time += session.travel.paths.route(at, definition.position).total_minutes()
		if cost > session.run.gold or (definition.hours > 0 and time > definition.hours * 50.0):
			continue
		var rate := (definition.pay - cost) / (time + 30.0)
		if definition.finishes != &"":
			rate += 1.0
		if rate > best_rate:
			best = request
			best_plan = plan
			best_rate = rate
	return best != null and _do_job(best, best_plan)


func _do_job(request: TownRequest, plan: Array[Array]) -> bool:
	var definition := request.definition
	if request.state == TownRequest.State.ASKING:
		if not _go(definition.position):
			return true
		session.requests.agree_to(request)
	for step in plan:
		if not _go(step[0].position):
			return true
		session.buy(step[0], step[1])
	if definition.wish != null:
		session.advance(DRAWING_MINUTES)
		for carried in session.run.bag.contents:
			if carried.goods == definition.goods and carried.can_be_enchanted():
				var cost := design_for(definition).cost()
				var have := session.run.bag.reagents()
				if cost.keys().all(
					func(r: ReagentDefinition) -> bool: return have.get(r, 0) >= cost[r]
				):
					session.enchant(carried, design_for(definition))
				break
	_go(definition.position)
	if request.is_open():
		session.requests.hand_over(request)
	log.append(
		(
			"%s %s %s, %d gold, energy %d"
			% [
				_when(),
				definition.id,
				"done" if request.state == TownRequest.State.DONE else "FAILED",
				session.run.gold,
				session.run.energy
			]
		)
	)
	return true


## What still has to be bought, as [place, stock index]. An empty step means it's sold out.
func _shopping_for(definition: RequestDefinition) -> Array[Array]:
	var wanted: Array[GoodsDefinition] = []
	var have := session.run.bag
	for i in definition.count - have.count_of(definition.goods):
		wanted.append(definition.goods)
	if definition.wish != null:
		if have.contents.any(definition.is_met_by):
			return []
		var cost := design_for(definition).cost()
		for reagent in cost:
			var goods := _goods_of(reagent)
			for i in cost[reagent] - have.count_of(goods):
				wanted.append(goods)
	var out: Array[Array] = []
	var taken := {}
	var places := session.town.places.duplicate()
	places.sort_custom(
		func(a: PlaceDefinition, b: PlaceDefinition) -> bool:
			return _sells(a, definition.goods) and not _sells(b, definition.goods)
	)
	for goods in wanted:
		var step := []
		for place: PlaceDefinition in places:
			for i in place.stock.size():
				var key := [place, i]
				if (
					step.is_empty()
					and place.stock[i].goods == goods
					and session.stock_left(place, i) > taken.get(key, 0)
				):
					taken[key] = taken.get(key, 0) + 1
					step = key
		out.append(step)
	return out


func _sells(place: PlaceDefinition, goods: GoodsDefinition) -> bool:
	return place.stock.any(func(l: StockLine) -> bool: return l.goods == goods)


func _goods_of(reagent: ReagentDefinition) -> GoodsDefinition:
	for place in session.town.places:
		for line in place.stock:
			if line.goods.reagent == reagent:
				return line.goods
	return null


func _sleep_until_morning() -> void:
	_go(_inn().position, false)
	session.travel.rest(
		TownClock.next_morning(session.run.minutes) - session.run.minutes + 1.0,
		session.has_bed_here()
	)


func _inn() -> PlaceDefinition:
	for place in session.town.places:
		if place.has_beds:
			return place
	return null


## Walks somewhere, resting when tired. Returns false if it can't be reached.
func _go(to: Vector2, may_rest: bool = true) -> bool:
	if may_rest and session.run.energy < TIRED:
		_go(_inn().position, false)
		session.travel.rest(session.travel.minutes_to_full(true), session.has_bed_here())
	while not session.is_at(to):
		var route := session.travel.plan_route(to)
		if route == null:
			return false
		session.travel.start_walking(route)
		while session.travel.is_walking():
			session.travel.walk(10.0)
		if session.run.energy <= 0.0:
			session.travel.rest(120.0, session.has_bed_here())
	return true


func _when() -> String:
	return "D%d %s" % [session.day(), TownClock.clock_text(session.run.minutes)]
