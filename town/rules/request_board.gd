class_name RequestBoard
extends RefCounted

## Who is asking for what: new people through the day, agreeing to them, handing things over, and
## people leaving when they can't wait any longer. Time runs from when they start asking.

signal changed
signal handed_over(request: TownRequest)
## Something the player agreed to wasn't done in time
signal missed(request: TownRequest)

var town: TownDefinition
var run: TownRun
var _rng := RandomNumberGenerator.new()


func _init(new_town: TownDefinition, new_run: TownRun) -> void:
	town = new_town
	run = new_run
	for request in run.requests:
		if request.asked_at < 0.0:
			request.asked_at = run.minutes


## The requests of the first morning
func open() -> void:
	for definition in town.opening_requests:
		_ask(definition)
	fill()


## Lets new people ask until enough do. Nobody asks twice at once, and nobody stands on the same
## spot as somebody else.
func fill() -> void:
	_rng.seed = hash([run.luck, floori(run.minutes)])
	var asking := run.requests.filter(
		func(r: TownRequest) -> bool: return r.state == TownRequest.State.ASKING
	)
	for i in town.asking_at_once - asking.size():
		var options := town.requests.filter(_may_ask)
		if options.is_empty():
			return
		_ask(options[_rng.randi_range(0, options.size() - 1)])


## Sends away everyone whose time is up
func expire() -> void:
	for request: TownRequest in run.requests.duplicate():
		if request.has_deadline() and run.minutes > request.deadline():
			var was_taken := request.state == TownRequest.State.TAKEN
			_end(request, TownRequest.State.MISSED)
			if was_taken:
				run.missed += 1
				missed.emit(request)


func agree_to(request: TownRequest) -> void:
	request.state = TownRequest.State.TAKEN
	changed.emit()


## The things in the bag that are what a request asks for, or none if there aren't enough
func answers_to(request: TownRequest) -> Array[CarriedGoods]:
	var out: Array[CarriedGoods] = []
	var count := 0
	for carried in run.bag.contents:
		if request.definition.is_met_by(carried):
			out.append(carried)
			count += carried.count
	if count < request.definition.count:
		out.clear()
	return out


func hand_over(request: TownRequest) -> void:
	var answers := answers_to(request)
	if answers.is_empty() or request.state != TownRequest.State.TAKEN:
		return
	var definition := request.definition
	if definition.wish == null:
		run.bag.take(definition.goods, definition.count)
	else:
		run.bag.contents.erase(answers[0])
	run.gold += definition.pay
	run.earned += definition.pay
	run.helped += 1
	if definition.finishes != &"":
		run.finished.append(definition.finishes)
	_end(request, TownRequest.State.DONE)
	handed_over.emit(request)
	changed.emit()


func _may_ask(definition: RequestDefinition) -> bool:
	if _day() < definition.first_day or definition.finishes in run.finished:
		return false
	if run.last_ended.has(definition.id):
		if _day() - run.last_ended[definition.id] < town.days_between_repeats:
			return false
	return run.requests.all(
		func(r: TownRequest) -> bool:
			return (
				r.definition.person != definition.person
				and r.definition.position != definition.position
			)
	)


func _ask(definition: RequestDefinition) -> void:
	var request := TownRequest.new()
	request.definition = definition
	request.asked_at = run.minutes
	run.requests.append(request)


func _end(request: TownRequest, state: TownRequest.State) -> void:
	request.state = state
	request.ended_at = run.minutes
	run.last_ended[request.definition.id] = _day()
	run.requests.erase(request)


func _day() -> int:
	return TownClock.day_of(run.minutes)
