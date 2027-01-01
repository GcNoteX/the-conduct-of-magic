class_name TownBot
extends RefCounted

## Plays the town prototype by the rules: it does whichever quest step it can afford, then makes
## things to sell and stands at a stall. It knows exactly what visitors want, so a person will be
## slower. Used to check that a run can be won, and about how long that takes.

## Minutes of game time a person would spend drawing one design
const DRAWING_MINUTES := 20.0
const TIRED := 25.0
## How many things it makes before setting up a stall
const WARES := 6
## Gold it keeps for the next things to enchant
const SAVED := 50

var session: TownSession
var log: PackedStringArray = []
## Which choice it takes in the last step of a quest that has more than one
var last_choice := 0
var _designs: Dictionary[String, EnchantingDesign] = {}
var _house: PlaceDefinition
var _made := 0


func _init(new_session: TownSession) -> void:
	session = new_session
	for place in session.town.places:
		if place.house_price > 0:
			_house = place


## Plays until the house is bought or the days run out. Returns whether it was bought.
func play(days: int) -> bool:
	while session.day() <= days:
		if session.run.gold >= _house.house_price:
			if go(_house.position):
				session.buy_house(_house)
				return true
		elif not (_learn_something() or _do_a_quest_step() or _sell_things()):
			_sleep_until_morning()
	return false


## Finishes a quest whatever it costs, without shopping. Returns whether it worked.
func finish(quest: QuestDefinition) -> bool:
	while not session.quests.is_done(quest):
		if not go(quest.position):
			return false
		session.quests.meet(quest)
		var choice := _choice_of(session.quests.step_of(quest))
		if choice.wanted != null and session.quests.thing_for(choice) == null:
			for lesson in _lessons():
				if not session.knows(lesson.shape):
					session.run.shapes.append(lesson.shape)
			var thing := CarriedGoods.create(_goods_for(choice.wanted), choice.wanted.count)
			if choice.wanted.wish != null:
				thing.design = design_for(thing.goods, choice.wanted.wish.wanted)
			session.run.bag.contents.append(thing)
		if not session.quests.can_choose(choice):
			return false
		session.quests.choose(quest, choice)
	return true


## The reagents and drawing to put enchantments on something, or null if it can't be done
func design_for(goods: GoodsDefinition, shapes: Array[EnchantmentShape]) -> EnchantingDesign:
	var key := "%s %s" % [goods.essence.id, shapes.map(func(s: Resource) -> String: return s.id)]
	if not _designs.has(key):
		var wish := EnchantingWish.new()
		wish.wanted = shapes
		var design := DesignSolver.solve(goods.essence, wish, _reagents(["ruby", "sapphire"]))
		if design == null:
			design = DesignSolver.solve(
				goods.essence, wish, _reagents(["ruby", "sapphire", "moonstone", "amber"])
			)
		_designs[key] = design
	return _designs[key]


## Walks somewhere, resting when tired. Returns false if it can't be reached.
func go(to: Vector2, may_rest: bool = true) -> bool:
	if may_rest and session.run.energy < TIRED:
		go(_inn().position, false)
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


func _learn_something() -> bool:
	for place in session.places():
		for lesson in place.lessons:
			if not session.knows(lesson.shape) and session.run.gold >= lesson.price + SAVED:
				if go(place.position):
					session.learn(lesson)
					_note("learned %s" % lesson.shape.display_name)
					return true
	return false


func _do_a_quest_step() -> bool:
	for quest in session.quest_people():
		if session.quests.is_done(quest):
			continue
		var choice := _choice_of(session.quests.step_of(quest))
		if choice.wanted != null and session.quests.thing_for(choice) == null:
			var shapes: Array[EnchantmentShape] = []
			if choice.wanted.wish != null:
				shapes = choice.wanted.wish.wanted
			if not shapes.all(session.knows):
				continue
			if not _make(_goods_for(choice.wanted), shapes, choice.wanted.count, 0):
				continue
		go(quest.position)
		session.quests.meet(quest)
		session.quests.choose(quest, choice)
		_note("%s, step %d" % [quest.title, session.quests.choices_made(quest).size()])
		return true
	return false


func _choice_of(step: QuestStep) -> QuestChoice:
	return step.choices[mini(last_choice, step.choices.size() - 1)]


## Makes things, stands at a stall until they're gone or nobody comes, and returns whether it
## was worth it
func _sell_things() -> bool:
	_make_wares()
	var is_any := session.run.bag.contents.any(
		func(c: CarriedGoods) -> bool: return c.design != null
	)
	if not is_any:
		return false
	var sold := 0
	for spot in session.town.stalls:
		go(spot.position)
		var stall := StallSession.new(session, spot)
		while stall.can_wait() and not stall.wares().is_empty() and not stall.is_quiet:
			stall.wait()
			while stall.phase == StallSession.Phase.WAITING:
				stall.pass_time(5.0)
			_serve(stall)
		sold += stall.sold
		_note("%s: sold %d for %d" % [spot.display_name, stall.sold, stall.earned])
	return sold > 0


func _serve(stall: StallSession) -> void:
	if stall.phase != StallSession.Phase.TALKING:
		return
	for carried in stall.wares():
		if stall.visitor.wanted.is_met_by(carried):
			stall.offer(carried)
			return
	stall.say_no()
	if stall.visitor.wanted.wish.wanted.all(session.knows):
		stall.write_down()


func _make_wares() -> void:
	for request in session.run.requests:
		var wanted := request.need.wanted
		if not session.run.bag.contents.any(wanted.is_met_by):
			if wanted.wish.wanted.all(session.knows):
				_make(_goods_for(wanted), wanted.wish.wanted, 1, 0)
	var known := session.run.shapes
	var sets: Array[Array] = []
	for shape in known:
		sets.append([shape])
	sets.append([known[0], known[1]])
	for i in WARES * 3:
		if session.run.bag.contents.size() >= WARES:
			return
		_made += 1
		var shapes: Array[EnchantmentShape] = []
		shapes.assign(sets[_made % sets.size()])
		var kind: GoodsDefinition.Kind = [
			GoodsDefinition.Kind.DAGGER, GoodsDefinition.Kind.RING, GoodsDefinition.Kind.AMULET
		][(_made / sets.size()) % 3]
		var wanted := WantedGoods.new()
		wanted.kinds = [kind]
		_make(_goods_for(wanted), shapes, 1, 0)


## Buys what something takes and makes it. Returns false, having bought nothing, if it can't.
func _make(goods: GoodsDefinition, shapes: Array[EnchantmentShape], count: int, keep: int) -> bool:
	var design: EnchantingDesign = null
	var wanted: Array[GoodsDefinition] = []
	for i in count - session.run.bag.count_of(goods):
		wanted.append(goods)
	if not shapes.is_empty():
		design = design_for(goods, shapes)
		if design == null:
			return false
		var cost := design.cost()
		for reagent in cost:
			for i in cost[reagent] - session.run.bag.count_of(_goods_of(reagent)):
				wanted.append(_goods_of(reagent))
	if not _buy(wanted, keep):
		return false
	if design == null:
		return session.run.bag.count_of(goods) >= count
	for carried in session.run.bag.contents:
		if carried.goods == goods and carried.design == null:
			session.advance(DRAWING_MINUTES)
			session.enchant(carried, design)
			return true
	return false


## Goes to buy things, unless they're sold out or cost too much
func _buy(wanted: Array[GoodsDefinition], keep: int) -> bool:
	var plan := _shopping_for(wanted)
	var price := 0
	for step in plan:
		if step.is_empty():
			return false
		price += step[0].stock[step[1]].price
	if price > session.run.gold - keep:
		return false
	for step in plan:
		if not go(step[0].position):
			return false
		session.buy(step[0], step[1])
	return true


## The cheapest thing on sale that is what somebody wants, before enchanting
func _goods_for(wanted: WantedGoods) -> GoodsDefinition:
	var best: StockLine = null
	for place in session.town.places:
		for line in place.stock:
			var is_essence_right := (
				wanted.wish == null
				or wanted.wish.essence == null
				or wanted.wish.essence == line.goods.essence
			)
			if wanted.is_right_kind(line.goods) and is_essence_right:
				if best == null or line.price < best.price:
					best = line
	return best.goods if best != null else null


## Where to buy things, as [place, stock index]. An empty step means it's sold out.
func _shopping_for(wanted: Array[GoodsDefinition]) -> Array[Array]:
	var out: Array[Array] = []
	var taken := {}
	for goods in wanted:
		var step := []
		for place in session.places():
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


func _reagents(ids: Array[String]) -> Dictionary[ReagentDefinition, int]:
	var out: Dictionary[ReagentDefinition, int] = {}
	for place in session.town.places:
		for line in place.stock:
			if line.goods.reagent != null and String(line.goods.id) in ids:
				out[line.goods.reagent] = 3
	return out


func _goods_of(reagent: ReagentDefinition) -> GoodsDefinition:
	for place in session.town.places:
		for line in place.stock:
			if line.goods.reagent == reagent:
				return line.goods
	return null


func _lessons() -> Array[LessonDefinition]:
	var out: Array[LessonDefinition] = []
	for place in session.town.places:
		out.append_array(place.lessons)
	return out


func _sleep_until_morning() -> void:
	go(_inn().position, false)
	session.travel.rest(
		TownClock.next_morning(session.run.minutes) - session.run.minutes + 1.0,
		session.has_bed_here()
	)


func _inn() -> PlaceDefinition:
	for place in session.town.places:
		if place.has_beds:
			return place
	return null


func _note(text: String) -> void:
	var time := TownClock.clock_text(session.run.minutes)
	log.append("D%d %s %s (%d gold)" % [session.day(), time, text, session.run.gold])
