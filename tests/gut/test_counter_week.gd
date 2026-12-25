extends GutTest

## The counter's week of demo customers and its growing rulebook: rules that start on a later
## day, the forged-ID and kingdom-ban rules, the right call for each customer from day 4 on, and
## the counter telling the player about a new rule and how many customers are waiting. That each
## job can be carved on its item is checked for every customer in test_customer_jobs.gd.

const DAY_SCENE := preload("res://day/day.tscn")
const COUNTER_SCENE := preload("res://counter/counter.tscn")
const DEMO_RULEBOOK := preload("res://counter/demo/demo_rulebook.tres")
const KEEN := preload("res://enchantments/patterns/keen.tres")
const KINDLE := preload("res://enchantments/patterns/kindle.tres")
const GLOW := preload("res://enchantments/patterns/glow.tres")
## The right call for each customer from day 4 on: true to accept
const RIGHT_CALLS := {
	"Hana Brisk": true,
	"Corin Vale": true,
	"Dace Morrow": false,
	"Lise Arden": true,
	"Pell Garrow": false,
	"Nim Sorrel": true,
	"Teo Marsh": false,
	"Ada Finch": true,
	"Gil Brand": false,
	"Rosa Penn": false,
	"Ivo Crane": true,
	"Bea Lorn": false,
}


func _visit(kingdom: String, wanted: Array[Enchantment], id: AdventurerId = null) -> CustomerVisit:
	var v := CustomerVisit.new()
	v.slip = CommissionSlip.new()
	v.slip.customer_name = "Ada Lane"
	v.slip.kingdom = kingdom
	v.slip.enchantments = wanted
	v.adventurer_id = id
	return v


func _id(branch: String) -> AdventurerId:
	var id := AdventurerId.new()
	id.holder_name = "Ada Lane"
	id.branch = branch
	return id


func _demo_visits() -> Array[CustomerVisit]:
	var counter: Counter = COUNTER_SCENE.instantiate()
	var out: Array[CustomerVisit] = counter.visits.duplicate()
	counter.free()
	return out


func test_a_rule_applies_from_its_first_day() -> void:
	var rule := CounterRule.new()
	rule.from_day = 4
	assert_false(rule.is_in_force(3), "not before its first day")
	assert_true(rule.is_in_force(4), "on its first day")
	assert_true(rule.is_in_force(9), "and every day after")


func test_the_demo_rulebook_grows_on_days_4_and_6() -> void:
	assert_eq(DEMO_RULEBOOK.rules_on(1).size(), 4, "four rules on day 1")
	assert_eq(DEMO_RULEBOOK.rules_on(3).size(), 4, "still four on day 3")
	assert_eq(DEMO_RULEBOOK.rules_on(4).size(), 5, "the forged-ID notice joins on day 4")
	assert_eq(DEMO_RULEBOOK.rules_on(6).size(), 6, "the Velmor ban joins on day 6")
	assert_true(DEMO_RULEBOOK.new_rules_on(4)[0] is KnownBranchRule, "day 4's new rule")
	assert_true(DEMO_RULEBOOK.new_rules_on(6)[0] is KingdomBanRule, "day 6's new rule")
	assert_eq(DEMO_RULEBOOK.new_rules_on(1), [], "day 1's rules aren't new, they're the start")
	assert_eq(DEMO_RULEBOOK.new_rules_on(5), [], "nothing new on day 5")


func test_a_rule_not_yet_in_force_finds_nothing() -> void:
	var v := _visit("Velmor", [KINDLE])
	var ban := KingdomBanRule.new()
	ban.kingdom = "Velmor"
	ban.banned = [KINDLE]
	ban.from_day = 6
	var book := Rulebook.new()
	book.rules = [ban]
	assert_eq(book.problems(v, 5), [], "the ban isn't checked before day 6")
	assert_eq(book.problems(v, 6).size(), 1, "and is from day 6")


func test_an_id_must_come_from_a_listed_branch() -> void:
	var rule := KnownBranchRule.new()
	rule.branches = ["Astren Hall", "Velmor Hall"]
	assert_eq(rule.check(_visit("Astren", [KEEN], _id("Astren Hall")), 4), "", "a real branch")
	assert_string_contains(
		rule.check(_visit("Astren", [KEEN], _id("Northmarch Hall")), 4), "Northmarch Hall"
	)
	assert_string_contains(rule.check(_visit("Astren", [KEEN], _id("")), 4), "no guild branch")
	assert_eq(rule.check(_visit("Astren", [GLOW]), 4), "", "no ID shown is another rule's job")


func test_a_kingdom_ban_beats_any_papers() -> void:
	var rule := KingdomBanRule.new()
	rule.kingdom = "Velmor"
	rule.banned = [KINDLE]
	var v := _visit("Velmor", [GLOW, KINDLE], _id("Velmor Hall"))
	v.permit = Permit.new()
	v.permit.holder_name = "Ada Lane"
	v.permit.covers = [KINDLE]
	v.permit.kingdoms = ["Velmor"]
	v.permit.expires_day = 30
	assert_eq(rule.check(v, 6), "Kindle is banned in Velmor", "a permit doesn't lift it")
	assert_eq(rule.check(_visit("Astren", [KINDLE]), 6), "", "other kingdoms aren't banned")
	assert_eq(rule.check(_visit("Velmor", [KEEN]), 6), "", "other enchantments aren't banned")


func test_the_demo_has_customers_every_day_of_the_week() -> void:
	var visits := _demo_visits()
	for d in range(1, 8):
		assert_true(visits.any(func(v: CustomerVisit) -> bool: return v.day == d), "day %d" % d)


func test_each_later_customer_has_the_intended_right_call() -> void:
	var seen := 0
	for v in _demo_visits():
		if v.day < 4:
			continue
		var who := v.slip.customer_name
		assert_true(RIGHT_CALLS.has(who), "%s has an intended call" % who)
		if not RIGHT_CALLS.has(who):
			continue
		seen += 1
		var problems := DEMO_RULEBOOK.problems(v, v.day)
		assert_eq(problems.is_empty(), RIGHT_CALLS[who], "%s: %s" % [who, problems])
		assert_ne(v.slip.remark, "", "%s says something at the counter" % who)
		assert_ne(v.slip.refused_remark, "", "%s says something if refused" % who)
	assert_eq(seen, RIGHT_CALLS.size(), "every later customer is in the demo")


func _make_day() -> Day:
	var day: Day = DAY_SCENE.instantiate()
	var plan := DayPlan.new()
	plan.counter_seconds = 60.0
	plan.inscribing_seconds = 60.0
	day.schedule = DaySchedule.new()
	day.schedule.days = [plan]
	add_child_autofree(day)  # No frames run in a test, so only advance() moves the clock
	return day


func test_the_counter_says_when_a_rule_is_new_and_who_is_waiting() -> void:
	var day := _make_day()
	var waiting := day.counter.waiting_count()
	assert_eq(day.counter._status_label.text, "", "no notice on day 1")
	assert_string_contains(day.counter._tag_label.text, "%d more waiting" % waiting)
	while day.day_number < 4:
		while not day.is_day_over():
			day.end_side()
		day.start_next_day()
	assert_eq(day.counter._status_label.text, "New in the rulebook today: rule 5.")
	assert_string_contains(day.counter._rules_text.text, "New today:")
	assert_string_contains(day.counter._remark_label.text, "cellar stairs")
	day.counter.refuse()
	assert_string_contains(day.counter._id_text.text, "Branch: Velmor Hall")


func test_an_empty_counter_shows_no_papers_and_says_when_the_demo_ends() -> void:
	var day := _make_day()
	while day.counter.current_visit() != null:
		day.counter.refuse()
	assert_false(day.counter._slip_panel.visible, "no slip on an empty counter")
	assert_false(day.counter._item_panel.visible, "nothing on the counter")
	assert_eq(day.counter._tag_label.text, "", "more customers come on later days")
	while day.day_number < day.counter.last_visit_day():
		while not day.is_day_over():
			day.end_side()
		day.start_next_day()
	while day.counter.current_visit() != null or day.counter.current_return() != null:
		if day.counter.current_return() != null:
			day.counter.hand_back()
		else:
			day.counter.refuse()
	assert_eq(day.counter._tag_label.text, "No more customers come in this demo after day 7.")


func test_a_refused_customer_says_their_line() -> void:
	var day := _make_day()
	while day.day_number < 4:
		while not day.is_day_over():
			day.end_side()
		day.start_next_day()
	day.counter.accept()
	day.counter.accept()
	day.counter.refuse()
	assert_string_contains(day.counter._status_label.text, "Refused Dace Morrow.")
	assert_string_contains(day.counter._status_label.text, "There are other shops.")


func test_the_tally_counts_the_calls_the_rulebook_agrees_with() -> void:
	var day := _make_day()
	day.counter.accept()
	day.counter.accept()
	while not day.is_day_over():
		day.end_side()
	assert_string_contains(day._day_over_text.text, "1 of 2 calls agreed with the rulebook.")


func test_some_later_customers_bring_items_to_weave() -> void:
	var weave := 0
	for v in _demo_visits():
		if v.day >= 4 and v.slip.item.needs_weaving():
			weave += 1
	assert_gte(weave, 3, "the week shows the weaving step at the table")
