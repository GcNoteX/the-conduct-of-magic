extends GutTest

## The enchantment workshop's search agrees with the game's own rules and with the test bench

const CONTENT := "res://enchanting/content/"
const LETTERS := {&"ruby": "R", &"sapphire": "S", &"moonstone": "M", &"amber": "A"}

var library: WorkshopLibrary
var prices: Dictionary[StringName, int]


func before_each() -> void:
	library = WorkshopLibrary.new()
	prices = TownUses.prices(library.town)


func _shape(id: StringName) -> EnchantmentShape:
	return library.find_id(WorkshopItem.Kind.ENCHANTMENT, id).draft


func _essence(id: StringName) -> EssenceDefinition:
	return library.find_id(WorkshopItem.Kind.ESSENCE, id).draft


func _study(focus: EnchantmentShape = null, wishes: Array[TownWish] = []) -> ContentStudy:
	var job := StudyJob.new(
		library.shapes(), library.essences(), library.reagents(), prices, focus, wishes
	)
	return job.run_all()


func _letters(orders: Array[StudiedOrder]) -> Array[String]:
	var out: Array[String] = []
	for order in orders:
		var word := ""
		for reagent in order.reagents:
			word += LETTERS[reagent.id]
		out.append(word)
	out.sort()
	return out


func test_it_finds_the_same_answers_as_the_test_bench() -> void:
	var study := _study(_shape(&"mending"))
	assert_eq(
		_letters(study.working(_shape(&"flaming_blade"), _essence(&"iron"))),
		["MR", "R", "RA", "RM", "RR", "RS"] as Array[String]
	)
	var iron := _essence(&"iron")
	assert_eq(_letters(study.together(_shape(&"flaming_blade"), iron)), ["RS"] as Array[String])
	assert_eq(_letters(study.together(_shape(&"warding"), iron)), ["AS", "MS"] as Array[String])
	assert_eq(
		_letters(study.together(_shape(&"flaming_blade"), _essence(&"ice"))),
		["RMS"] as Array[String]
	)
	assert_has(_letters(study.working(_shape(&"tempering"), _essence(&"molten_steel"))), "ARS")


func test_ways_and_pairs_agree_with_the_solver() -> void:
	var focus := _shape(&"warding")
	var study := _study(focus)
	assert_eq(study.orders.size(), 20 + 84 + 84)
	for order in study.orders:
		if order.essence.id != &"iron":
			continue
		var board := EnchantingBoard.new(order.essence, [])
		board.binding = Binding.grown(order.essence, order.reagents)
		for shape in study.shapes:
			assert_eq(order.ways.get(shape, 0), board.placements(shape, true).size())
			if shape == focus:
				continue
			var wish := EnchantingWish.new()
			wish.wanted = [focus, shape]
			var design := DesignSolver.solve_row(order.essence, wish, order.reagents)
			assert_eq(order.beside.has(shape), design != null, order.describe())


func test_cheapest_and_shortest() -> void:
	var study := _study()
	var orders := study.working(_shape(&"flaming_blade"), _essence(&"iron"))
	assert_eq(_letters([orders[0]]), ["R"] as Array[String])
	assert_eq(ContentStudy.cheapest(orders).cost, prices[&"ruby"])
	assert_eq(prices[&"ruby"], 4, "the lowest price in town")
	prices.erase(&"ruby")
	assert_null(ContentStudy.cheapest(_study().working(_shape(&"flaming_blade"))))


func test_harder_things_score_higher() -> void:
	var study := _study()
	var easy := study.hardness(_shape(&"warding"))
	var hard := study.hardness(_shape(&"tempering"))
	assert_between(easy, 0.0, 100.0)
	assert_gt(hard, easy)


func test_useful_and_needed_reagents() -> void:
	var study := _study()
	var ruby: ReagentDefinition = library.find_id(WorkshopItem.Kind.REAGENT, &"ruby").draft
	assert_true(study.is_needed(ruby, _shape(&"flaming_blade")))
	assert_true(study.is_useful(ruby, _shape(&"flaming_blade")))
	assert_false(study.is_needed(ruby, _shape(&"warding")))


func test_turned_and_flipped_shapes_are_the_same() -> void:
	var shape := _shape(&"tempering")
	for turn in EnchantmentShape.TURNS:
		var other: EnchantmentShape = shape.duplicate(true)
		ShapeEditing.turn(other, turn)
		assert_true(ShapeCompare.same(shape, other), "turn %d" % turn)
	var different: EnchantmentShape = shape.duplicate(true)
	different.types[0] = library.plain()
	assert_false(ShapeCompare.same(shape, different))
	assert_true(ShapeCompare.same(shape, different, false))


func test_a_larger_shape_contains_a_smaller_one() -> void:
	var small := _shape(&"warding")
	var big: EnchantmentShape = small.duplicate(true)
	ShapeEditing.add_thread(big, Vector2i(1, 0), Vector2i(2, 0), library.plain())
	assert_true(ShapeCompare.contains(big, small))
	assert_false(ShapeCompare.contains(small, big))
	assert_false(ShapeCompare.contains(_shape(&"tempering"), small))
	# The board agrees: drawing the larger one takes in the finished smaller one
	var ruby: ReagentDefinition = library.find_id(WorkshopItem.Kind.REAGENT, &"amber").draft
	var board := EnchantingBoard.new(_essence(&"iron"), [small, big])
	board.insert(ruby)
	board.insert(library.find_id(WorkshopItem.Kind.REAGENT, &"moonstone").draft)
	for p in board.placements(big, true).slice(0, 1):
		for t in p.threads():
			var ends := Binding.thread_ends(t)
			board.draw_thread(ends[0], ends[1])
			board.settle(ends[0])
	assert_eq(board.placed.size(), 1)
	assert_eq(board.placed[0].shape, big)


func test_a_node_that_can_be_anything_fits_every_type() -> void:
	var shape: EnchantmentShape = _shape(&"flaming_blade").duplicate(true)
	var before := _study().working(_shape(&"flaming_blade")).size()
	shape.types.fill(WorkshopLibrary.ANY_NODE)
	var item := library.find_id(WorkshopItem.Kind.ENCHANTMENT, &"flaming_blade")
	item.draft = shape
	assert_gt(_study().working(shape).size(), before)
	var iron := _essence(&"iron")
	var board := EnchantingBoard.new(iron, [shape])
	board.insert(library.reagents()[0])
	board.insert(library.reagents()[3])
	var spot := board.placements(shape, true)[0]
	assert_true(spot.matches(board.binding.nodes))


func test_everything_the_town_asks_for_can_be_made() -> void:
	var wishes := TownUses.wishes(library.town)
	assert_gt(wishes.size(), 20)
	var study := _study(null, wishes)
	for wish in wishes:
		assert_true(study.wishes[wish.key()], wish.key())


func test_a_changed_reagent_says_what_it_breaks() -> void:
	var wishes := TownUses.wishes(library.town)
	var before := _study(null, wishes)
	var ruby := library.find_id(WorkshopItem.Kind.REAGENT, &"ruby")
	library.history.edit(
		ruby, "Node", func(r: ReagentDefinition) -> void: r.growth.element = library.plain()
	)
	var after := _study(null, wishes)
	var report := ImpactReport.compare(before, after, wishes)
	assert_false(report.losses().is_empty())
	var texts := report.lines.map(func(line: Dictionary) -> String: return line.text)
	assert_has(texts, "Flaming Blade can’t be made on ice, iron and molten steel any more.")
	assert_eq(report.lines[0].turn, ImpactReport.Turn.LOST, "the worst comes first")
	assert_eq(ImpactReport.compare(before, before, wishes).lines.size(), 0)


func test_the_search_runs_in_small_pieces() -> void:
	var job := StudyJob.new(library.shapes(), library.essences(), library.reagents(), prices)
	assert_false(job.is_done())
	job.run_for(1)
	assert_between(job.progress(), 0.0, 0.9)
	assert_eq(job.run_all().orders.size(), 188)
	assert_eq(job.progress(), 1.0)


func test_the_town_says_where_things_are_learned_and_sold() -> void:
	var saved := func(id: StringName) -> EnchantmentShape:
		return library.find_id(WorkshopItem.Kind.ENCHANTMENT, id).saved
	assert_has(TownUses.lessons(library.town, saved.call(&"mending")), "Known from the start")
	assert_has(TownUses.lessons(library.town, saved.call(&"warding")), "Library, for 70 gold")
	assert_eq(TownUses.sellers(library.town, &"ruby").size(), 2)
	var users := TownUses.files_needing(CONTENT + "enchantments/tempering.tres", library.town)
	assert_has(users, "res://town/content/visitors/hob_temper.tres")


func test_it_says_which_nodes_are_wrong_where_it_almost_fits() -> void:
	var library := WorkshopLibrary.new()
	var ice := library.find_id(WorkshopItem.Kind.ESSENCE, &"ice").draft as EssenceDefinition
	var ruby := library.find_id(WorkshopItem.Kind.REAGENT, &"ruby").draft as ReagentDefinition
	# One ruby has fire, plain and fire in a row along its edge, and no water anywhere
	var shape := EnchantmentShape.new()
	shape.id = &"near"
	var fire: NodeType = ruby.growth.element
	var is_water := func(t: NodeType) -> bool: return t.id == &"water"
	var water: NodeType = library.node_types.filter(is_water)[0]
	ShapeEditing.add_thread(shape, Vector2i(1, 0), Vector2i(0, 1), library.plain())
	ShapeEditing.add_thread(shape, Vector2i(0, 1), Vector2i(-1, 1), water)
	ShapeEditing.set_type(shape, Vector2i(1, 0), fire)
	var miss := NearMiss.on(Binding.grown(ice, [ruby] as Array[ReagentDefinition]), shape)
	assert_eq(miss.wrong.size(), 1)
	assert_eq(miss.describe(), "It needs water where fire grows.")
	var study := (
		StudyJob
		. new(
			[shape] as Array[EnchantmentShape],
			[ice] as Array[EssenceDefinition],
			[ruby] as Array[ReagentDefinition],
			{},
			shape
		)
		. run_all()
	)
	assert_false(study.can_be_made(shape))
	assert_eq(study.closest.order.reagents.size(), 1, "the shortest of the closest")
	# What can be made has nothing that is closest
	var blade := _shape(&"flaming_blade")
	assert_null(_study(blade).closest)


func test_how_hard_it_is_in_words() -> void:
	assert_eq(PlainWords.difficulty(39.0), "easy")
	assert_eq(PlainWords.difficulty(40.0), "tricky")
	assert_eq(PlainWords.difficulty(70.0), "hard")
	assert_eq(PlainWords.difficulty(-1.0), "can’t be made")
