extends GutTest

## The enchanting rules give the same answers as the test bench Gavin played

const CONTENT := "res://enchanting/content/"
const BENCH := "res://tests/fixtures/test_bench_bindings.json"

var _reagents := {
	"R": load(CONTENT + "reagents/ruby.tres"),
	"S": load(CONTENT + "reagents/sapphire.tres"),
	"M": load(CONTENT + "reagents/moonstone.tres"),
	"A": load(CONTENT + "reagents/amber.tres"),
}
var _types := {
	"f": load(CONTENT + "node_types/fire.tres"),
	"w": load(CONTENT + "node_types/water.tres"),
	"p": load(CONTENT + "node_types/plain.tres"),
}
var _iron: EssenceDefinition = load(CONTENT + "essences/iron.tres")
var _steel: EssenceDefinition = load(CONTENT + "essences/molten_steel.tres")
var _ice: EssenceDefinition = load(CONTENT + "essences/ice.tres")
var _flame: EnchantmentShape = load(CONTENT + "enchantments/flaming_blade.tres")
var _mend: EnchantmentShape = load(CONTENT + "enchantments/mending.tres")
var _ward: EnchantmentShape = load(CONTENT + "enchantments/warding.tres")
var _temper: EnchantmentShape = load(CONTENT + "enchantments/tempering.tres")


func _row(letters: String) -> Array[ReagentDefinition]:
	var out: Array[ReagentDefinition] = []
	for letter in letters:
		out.append(_reagents[letter])
	return out


## The rows of up to `length` reagents that hold every shape in `wanted`, as letters
func _rows_that_work(
	essence: EssenceDefinition, wanted: Array[EnchantmentShape], length: int
) -> Array[String]:
	var out: Array[String] = []
	var bench: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BENCH))
	var wish := _wish(wanted)
	for letters: String in bench:
		if letters.length() > length:
			continue
		if DesignSolver.solve_row(essence, wish, _row(letters)) != null:
			out.append(letters)
	out.sort()
	return out


func _draw(board: EnchantingBoard, p: PlacedEnchantment) -> void:
	for t in p.threads():
		var ends := Binding.thread_ends(t)
		board.draw_thread(ends[0], ends[1])
	board.settle(p.cells()[0])


func test_every_row_of_reagents_grows_the_same_binding_as_the_test_bench() -> void:
	var bench: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BENCH))
	assert_eq(bench.size(), 84)
	for letters: String in bench:
		var binding := Binding.grown(_steel, _row(letters))
		var count := 0
		for letter: String in bench[letters]:
			for entry: Array in bench[letters][letter]:
				var cell := Vector2i(int(entry[0]), int(entry[1]))
				count += 1
				if binding.nodes.get(cell) != _types[letter]:
					fail_test("%s: wrong node at %s" % [letters, cell])
				elif binding.added_by[cell] != int(entry[2]):
					fail_test("%s: wrong reagent at %s" % [letters, cell])
		assert_eq(binding.nodes.size(), count, letters)


func test_practice_orders_have_the_same_answers_as_the_test_bench() -> void:
	assert_eq(_rows_that_work(_iron, [_flame], 2), ["MR", "R", "RA", "RM", "RR", "RS"])
	assert_eq(_rows_that_work(_iron, [_flame, _mend], 2), ["RS"])
	assert_eq(_rows_that_work(_iron, [_mend, _ward], 2), ["AS", "MS"])
	assert_has(_rows_that_work(_steel, [_temper], 3), "ARS")


func test_ice_puts_out_fire_beside_water() -> void:
	# The bench's seventh order: only this row works
	assert_eq(_rows_that_work(_ice, [_flame, _mend], 3), ["RMS"])


func test_a_drawn_shape_wakes_up_and_claims_its_threads() -> void:
	var board := EnchantingBoard.new(_iron, [_flame, _mend])
	watch_signals(board)
	board.insert(_reagents["R"])
	var spot := board.placements(_flame, true)[0]
	_draw(board, spot)
	assert_eq(board.placed.size(), 1)
	assert_eq(board.placed[0].shape, _flame)
	assert_true(board.threads.is_empty())
	assert_signal_emitted(board, "completed")
	var ends := Binding.thread_ends(spot.threads()[0])
	assert_false(board.draw_thread(ends[0], ends[1]), "a claimed thread can't be drawn again")


func test_an_unfinished_shape_stays_asleep() -> void:
	var board := EnchantingBoard.new(_iron, [_flame])
	board.insert(_reagents["R"])
	var lines := board.placements(_flame, true)[0].threads()
	for t in lines.slice(1):
		var ends := Binding.thread_ends(t)
		board.draw_thread(ends[0], ends[1])
	board.settle(Binding.thread_ends(lines[1])[0])
	assert_eq(board.placed.size(), 0)
	assert_eq(board.threads.size(), lines.size() - 1)
	assert_false(board.can_enchant())


func test_the_wrong_runes_are_pointed_out() -> void:
	var board := EnchantingBoard.new(_iron, [_mend])
	board.insert(_reagents["R"])
	assert_eq(board.placements(_mend, true).size(), 0)
	_draw(board, board.placements(_mend, false)[0])
	assert_eq(board.placed.size(), 0)
	assert_gt(board.wrong_nodes.size(), 0)


func test_taking_out_a_reagent_turns_what_no_longer_fits_into_plain_threads() -> void:
	var board := EnchantingBoard.new(_iron, [_mend])
	board.insert(_reagents["M"])
	board.insert(_reagents["S"])
	_draw(board, board.placements(_mend, true)[0])
	assert_eq(board.placed.size(), 1)
	board.take_out(1)
	assert_eq(board.placed.size(), 0)
	for t in board.threads:
		for cell in Binding.thread_ends(t):
			assert_true(board.binding.nodes.has(cell))


func test_only_so_many_reagents_fit() -> void:
	var board := EnchantingBoard.new(_iron, [])
	for i in 3:
		board.insert(_reagents["R"])
	assert_eq(board.reagents.size(), 2)


func test_enough_lit_fire_wells_heat_molten_steel() -> void:
	var board := EnchantingBoard.new(_steel, [])
	board.insert(_reagents["R"])
	board.insert(_reagents["R"])
	assert_eq(board.lit_wells(_types["f"]), 0)
	assert_eq(board.traits().size(), 0)
	for t in board.binding.all_threads():
		var ends := Binding.thread_ends(t)
		board.draw_thread(ends[0], ends[1])
	assert_gte(board.lit_wells(_types["f"]), 7)
	assert_eq(board.traits(), _steel.traits)
	# Made again, or opened again, it's still heated
	var again := EnchantingBoard.new(_steel, board.known)
	again.reopen(board.to_design())
	assert_eq(again.traits(), _steel.traits)


func test_a_solved_design_fits_its_own_binding() -> void:
	var stock: Dictionary[ReagentDefinition, int] = {
		_reagents["R"]: 2, _reagents["S"]: 1, _reagents["A"]: 1
	}
	var design := DesignSolver.solve(_steel, _wish([_temper, _ward]), stock)
	assert_not_null(design)
	assert_eq(design.shapes().size(), 2)
	var nodes := Binding.grown(_steel, design.reagents).nodes
	for p in design.placed:
		assert_true(p.matches(nodes))
	var cost := design.cost()
	for reagent in cost:
		assert_lte(cost[reagent], stock.get(reagent, 0))


func _wish(wanted: Array[EnchantmentShape]) -> EnchantingWish:
	var out := EnchantingWish.new()
	out.wanted = wanted
	return out
