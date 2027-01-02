class_name HudLedger
extends RefCounted

## What every layout of the heads-up display shows and can do: the jobs, the bag in the order
## and with the filter the player picked, and what was clicked in it. The layouts only draw it.

## Something was picked, sorted or filtered
signal changed
signal wants_rest
signal wants_menu
signal wants_to_enchant(carried: CarriedGoods)
signal wants_to_visit(spot: MapSpot)
signal wants_story(quest: QuestDefinition)

const ORDER_NAMES: Dictionary[InterfacePreferences.BagOrder, String] = {
	InterfacePreferences.BagOrder.PACKED: "As packed",
	InterfacePreferences.BagOrder.KIND: "By kind",
	InterfacePreferences.BagOrder.WORTH: "By worth",
}
const FILTER_NAMES: Dictionary[InterfacePreferences.BagFilter, String] = {
	InterfacePreferences.BagFilter.ALL: "All",
	InterfacePreferences.BagFilter.PLAIN: "Plain",
	InterfacePreferences.BagFilter.ENCHANTED: "Enchanted",
	InterfacePreferences.BagFilter.MATERIALS: "Materials",
}

var session: TownSession
## What was clicked in the bag, or null
var picked: CarriedGoods


func show_session(new_session: TownSession) -> void:
	session = new_session
	picked = null


## Everything to do: quests going on, requests from a stall, then quests that are done
func jobs() -> Array[HudJob]:
	var out: Array[HudJob] = []
	var done: Array[HudJob] = []
	for quest in session.quests.met_quests():
		if session.quests.is_done(quest):
			done.append(
				HudJob.create("✓ %s" % quest.title, quest.person, wants_story.emit.bind(quest))
			)
			continue
		var text := "%s. %s" % [quest.title, session.quests.step_of(quest).task]
		if session.quests.is_ready(quest):
			text += " You’re ready."
		out.append(HudJob.create(text, quest.person, wants_to_visit.emit.bind(quest)))
	for request in session.run.requests:
		var need := request.need
		var text := (
			"%s, for the %s" % [need.wanted.describe(), request.spot.display_name.to_lower()]
		)
		if session.run.bag.contents.any(need.wanted.is_met_by):
			text += ". You have one"
		out.append(HudJob.create(text, need.person, wants_to_visit.emit.bind(request.spot)))
	out.append_array(done)
	return out


## How many jobs are still open
func open_jobs() -> int:
	return (
		session.quests.met_quests().size()
		- session.quests.done_count()
		+ session.run.requests.size()
	)


func bag_title() -> String:
	return "Bag, %d of %d slots" % [session.run.bag.used_slots(), TownBag.SLOTS]


## Everything in the bag in the order the player picked. The bag itself stays as it was packed.
func items() -> Array[CarriedGoods]:
	var packed := session.run.bag.contents
	var out := packed.duplicate()
	var rank: Callable
	match Settings.interface.bag_order:
		InterfacePreferences.BagOrder.KIND:
			rank = func(c: CarriedGoods) -> float: return float(_kind_rank(c))
		InterfacePreferences.BagOrder.WORTH:
			rank = func(c: CarriedGoods) -> float: return -float(session.town.worth_of(c))
		_:
			return out
	# Sorting isn't stable by itself, so equal things keep the order they were packed in
	out.sort_custom(
		func(a: CarriedGoods, b: CarriedGoods) -> bool:
			var gap: float = rank.call(a) - rank.call(b)
			return gap < 0.0 if not is_zero_approx(gap) else packed.find(a) < packed.find(b)
	)
	return out


func is_shown(carried: CarriedGoods) -> bool:
	match Settings.interface.bag_filter:
		InterfacePreferences.BagFilter.PLAIN:
			return carried.can_be_enchanted() and carried.design == null
		InterfacePreferences.BagFilter.ENCHANTED:
			return carried.design != null
		InterfacePreferences.BagFilter.MATERIALS:
			return not carried.can_be_enchanted()
	return true


func pick(carried: CarriedGoods) -> void:
	picked = carried
	changed.emit()


func cycle_order() -> void:
	var next := (Settings.interface.bag_order + 1) % InterfacePreferences.BagOrder.size()
	Settings.interface.bag_order = next as InterfacePreferences.BagOrder
	changed.emit()


func cycle_filter() -> void:
	var next := (Settings.interface.bag_filter + 1) % InterfacePreferences.BagFilter.size()
	Settings.interface.bag_filter = next as InterfacePreferences.BagFilter
	changed.emit()


## Throws away some of a stack, or all of it
func throw_away(carried: CarriedGoods, count: int) -> void:
	if count >= carried.count:
		session.throw_away(carried)
	else:
		carried.count -= count
		session.changed.emit()
	# During a walk nothing else would show that it's gone
	changed.emit()


## Items to enchant by what they are, then materials
func _kind_rank(carried: CarriedGoods) -> int:
	return carried.goods.kind if carried.can_be_enchanted() else GoodsDefinition.Kind.size()
