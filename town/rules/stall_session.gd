@tool
class_name StallSession
extends RefCounted

## One stay at a stall: waiting for somebody, hearing what they need, and offering them something
## from the bag. Nobody queues, and packing up is always fine.

signal changed

enum Phase { EMPTY, WAITING, TALKING, LEAVING }

const OPENS := 360.0
const CLOSES := 1320.0
const AFTERNOON := 720.0
const EVENING := 1080.0
## Minutes until somebody comes by
const SHORTEST_WAIT := 15
const LONGEST_WAIT := 35
## How many things somebody looks at before giving up
const TRIES := 2
## How many requests the player can have written down at once
const MOST_REQUESTS := 6
## How much more people pay for what was made for them, in percent
const MADE_TO_ORDER := 20
## Minutes before the same person comes by again, and days before they need the same thing again
const PERSON_RETURNS := 600.0
const NEED_RETURNS := 3
## People who need something the player can't make yet come this much less often
const KNOWN_WEIGHT := 4
const CAME_BACK := "Did you make it? You said you’d try."

var session: TownSession
var spot: StallSpot
var phase := Phase.EMPTY
var visitor: VisitorNeed
## The request the visitor came back for, or null
var request: StallRequest
var speech := ""
## Whether the visitor leaving would come back for something made for them
var can_write_down := false
var waiting_left := 0.0
var tries_left := 0
## What the visitor bought something for, or 0
var price_paid := 0
## Why it was that much, in plain words
var price_reason := ""
var sold := 0
var earned := 0
## Set when somebody was waited for and nobody came
var is_quiet := false

var _opened_at := 0.0
## Whether somebody who came back has been here during this stay
var _has_returned := false
var _rng := RandomNumberGenerator.new()


func _init(new_session: TownSession, new_spot: StallSpot) -> void:
	session = new_session
	spot = new_spot
	_opened_at = session.run.minutes
	_rng.seed = hash([session.run.luck, floori(_opened_at), spot.id])


static func part_of(now: float) -> VisitorNeed.Part:
	var time := fposmod(now, TownClock.DAY)
	if time < AFTERNOON:
		return VisitorNeed.Part.MORNING
	return VisitorNeed.Part.AFTERNOON if time < EVENING else VisitorNeed.Part.EVENING


## What is laid out: everything in the bag that has been enchanted
func wares() -> Array[CarriedGoods]:
	return session.run.bag.contents.filter(func(c: CarriedGoods) -> bool: return c.design != null)


## Whether anybody is out at this hour
func is_open() -> bool:
	var time := fposmod(session.run.minutes, TownClock.DAY)
	return time >= OPENS and time < CLOSES


func can_wait() -> bool:
	return is_open() and phase in [Phase.EMPTY, Phase.LEAVING]


func wait() -> void:
	if not can_wait():
		return
	_clear_visitor()
	phase = Phase.WAITING
	is_quiet = false
	waiting_left = _rng.randi_range(SHORTEST_WAIT, LONGEST_WAIT)
	changed.emit()


## Lets time pass while waiting, until somebody comes
func pass_time(minutes: float) -> void:
	if phase != Phase.WAITING:
		return
	var step := minf(minutes, waiting_left)
	waiting_left -= step
	session.advance(step)
	if waiting_left <= 0.0:
		_arrive()


## What the visitor would pay, whether or not it's what they need
func price_of(carried: CarriedGoods) -> int:
	var price := float(carried.goods.worth)
	for shape in carried.design.shapes():
		var worth := float(session.town.shape_worth.get(shape, 0))
		price += worth if shape in visitor.wanted.wish.wanted else worth / 2.0
	var more := visitor.tip + (MADE_TO_ORDER if request != null else 0)
	return roundi(price * (100.0 + more) / 100.0)


## How the price of something comes about, starting from what it's worth to anybody
func reason_for(carried: CarriedGoods) -> String:
	var out := "Worth %d gold." % session.town.worth_of(carried)
	var unasked: PackedStringArray = []
	for shape in carried.design.shapes():
		if shape not in visitor.wanted.wish.wanted:
			unasked.append(shape.display_name)
	if not unasked.is_empty():
		out += " Only half for %s, which they didn’t ask for." % " and ".join(unasked)
	if request != null:
		out += " %d%% more, as you made it for them." % MADE_TO_ORDER
	if visitor.tip > 0:
		out += " %d%% on top as a tip." % visitor.tip
	return out


## Shows the visitor something. Returns whether they bought it.
func offer(carried: CarriedGoods) -> bool:
	if phase != Phase.TALKING or carried not in wares():
		return false
	if visitor.wanted.is_met_by(carried):
		_sell(carried)
		return true
	tries_left -= 1
	var right_kind := visitor.wanted.is_right_kind(carried.goods)
	speech = visitor.hint if right_kind else "I was hoping for %s." % visitor.wanted.kinds_text()
	if tries_left < 1:
		_let_go()
	changed.emit()
	return false


## Tells the visitor there's nothing for them
func say_no() -> void:
	if phase != Phase.TALKING:
		return
	speech = ""
	_let_go()
	changed.emit()


## Writes down what the visitor wants, so they come back for it another time
func write_down() -> void:
	if not can_write_down:
		return
	var out := StallRequest.new()
	out.need = visitor
	out.spot = spot
	out.asked_at = session.run.minutes
	session.run.requests.append(out)
	can_write_down = false
	speech = "I’ll look for you here next time."
	changed.emit()
	session.changed.emit()


func _arrive() -> void:
	request = _returning()
	visitor = request.need if request != null else _somebody()
	if visitor == null:
		phase = Phase.EMPTY
		is_quiet = true
	else:
		phase = Phase.TALKING
		tries_left = TRIES
		# Once is enough in a stay; after that they say again what they need
		var asks_back := request != null and not _has_returned
		_has_returned = _has_returned or request != null
		speech = CAME_BACK if asks_back else visitor.words
		session.run.last_seen[visitor.person.id] = session.run.minutes
	changed.emit()


## Somebody who asked for something before this stay that the player has now
func _returning() -> StallRequest:
	for written in session.run.requests:
		if written.spot == spot and written.asked_at < _opened_at:
			if wares().any(written.need.wanted.is_met_by):
				return written
	return null


func _somebody() -> VisitorNeed:
	var options: Array[VisitorNeed] = []
	for need: VisitorNeed in spot.visitors.filter(_may_come):
		var weight := KNOWN_WEIGHT if need.wanted.wish.wanted.all(session.knows) else 1
		for i in weight:
			options.append(need)
	return options[_rng.randi_range(0, options.size() - 1)] if not options.is_empty() else null


func _may_come(need: VisitorNeed) -> bool:
	var run := session.run
	if need.parts & part_of(run.minutes) == 0:
		return false
	if need.needs_finished != &"" and need.needs_finished not in run.finished:
		return false
	if run.last_needed.has(need.id) and session.day() - run.last_needed[need.id] < NEED_RETURNS:
		return false
	var seen: float = run.last_seen.get(need.person.id, -PERSON_RETURNS)
	if run.minutes - seen < PERSON_RETURNS:
		return false
	return run.requests.all(func(r: StallRequest) -> bool: return r.need.person != need.person)


func _sell(carried: CarriedGoods) -> void:
	var price := price_of(carried)
	price_reason = reason_for(carried)
	var run := session.run
	run.bag.contents.erase(carried)
	run.gold += price
	run.earned += price
	run.sold += 1
	run.last_needed[visitor.id] = session.day()
	run.requests.erase(request)
	price_paid = price
	sold += 1
	earned += price
	speech = visitor.thanks
	can_write_down = false
	phase = Phase.LEAVING
	changed.emit()
	session.changed.emit()


## The visitor turns to go without having bought anything
func _let_go() -> void:
	phase = Phase.LEAVING
	can_write_down = request == null and session.run.requests.size() < MOST_REQUESTS
	var parting := "If you ever make one, I’d come back for it."
	if not can_write_down:
		parting = "Another time, then."
	speech = ("%s %s" % [speech, parting]).strip_edges()
	session.run.last_needed[visitor.id] = session.day()


func _clear_visitor() -> void:
	visitor = null
	request = null
	price_paid = 0
	price_reason = ""
	speech = ""
	can_write_down = false
