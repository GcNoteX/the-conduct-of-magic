extends GutTest

## Weaving (plan 0013): cells come from an item's silhouette at a resolution, the player places
## magic nodes up to a cap, and the weave becomes the map the inscribing board reads.

const COARSE := preload("res://weaving/resolutions/coarse.tres")
const EVEN := preload("res://weaving/resolutions/even.tres")
const FINE := preload("res://weaving/resolutions/fine.tres")
const CATALOGUE_DIR := "res://items/catalogue/"


func _catalogue() -> Array[EnchantableItemDefinition]:
	var out: Array[EnchantableItemDefinition] = []
	for f in DirAccess.get_files_at(CATALOGUE_DIR):
		if f.ends_with(".tres"):
			out.append(load(CATALOGUE_DIR.path_join(f)))
	return out


func _connected(cells: Array[Vector2i]) -> bool:
	if cells.is_empty():
		return false
	var seen: Dictionary[Vector2i, bool] = {cells[0]: true}
	var todo: Array[Vector2i] = [cells[0]]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for n in Hex.neighbours(c):
			if n in cells and not seen.has(n):
				seen[n] = true
				todo.append(n)
	return seen.size() == cells.size()


func test_every_catalogue_item_weaves_into_one_connected_map() -> void:
	var items := _catalogue()
	assert_gt(items.size(), 0, "the catalogue has items")
	for def in items:
		for res: WeaveResolution in [COARSE, EVEN, FINE]:
			var w := Weaver.new(def, res)
			var cells := w.get_cells()
			assert_gt(cells.size(), 8, "%s at %s has cells" % [def.id, res.display_name])
			assert_true(_connected(cells), "%s at %s is connected" % [def.id, res.display_name])


func test_finer_resolutions_have_more_cells_and_nodes() -> void:
	var def: EnchantableItemDefinition = load(CATALOGUE_DIR + "lute.tres")
	var coarse := Weaver.new(def, COARSE)
	var fine := Weaver.new(def, FINE)
	assert_gt(fine.get_cells().size(), coarse.get_cells().size())
	assert_eq(fine.node_cap(), coarse.node_cap() + 4)


func test_nodes_need_a_cell_between_them_and_respect_the_cap() -> void:
	var def: EnchantableItemDefinition = load(CATALOGUE_DIR + "chest.tres")
	var w := Weaver.new(def, EVEN)
	var cells := w.get_cells()
	cells.sort()
	var first := cells[cells.size() / 2]
	assert_eq(w.toggle(first), "")
	for n in Hex.neighbours(first):
		if w.has_cell(n):
			assert_ne(w.check_node(n), "", "a neighbour is too close")
	assert_ne(w.check_node(Vector2i(999, 999)), "", "off the item")
	w.suggest()
	assert_eq(w.nodes.size(), w.node_cap(), "suggest fills the cap")
	for c in cells:
		if c not in w.nodes:
			assert_ne(w.check_node(c), "", "no room past the cap")
			break
	assert_eq(w.toggle(first), "", "clicking a node removes it")
	assert_eq(w.nodes.size(), w.node_cap() - 1)


func test_the_woven_map_drives_the_inscribing_board() -> void:
	var def: EnchantableItemDefinition = load(CATALOGUE_DIR + "kite_shield.tres")
	var w := Weaver.new(def, FINE)
	w.suggest()
	var map := w.to_map()
	assert_eq(map.get_cells().size(), w.get_cells().size())
	assert_eq(map.get_magic_nodes().size(), w.nodes.size())
	assert_eq(map.edge_runes_at(w.nodes[0]).total(), 1)
	var inst := ItemInstance.new()
	inst.definition = def
	assert_true(inst.needs_weaving())
	inst.woven_map = map
	assert_false(inst.needs_weaving())
	assert_true(inst.can_reweave())
	var board := InscriptionBoard.new(inst, Player.new())
	assert_eq(board.get_cells().size(), map.get_cells().size())


func test_changing_resolution_keeps_nodes_that_still_fit() -> void:
	var def: EnchantableItemDefinition = load(CATALOGUE_DIR + "cloak.tres")
	var w := Weaver.new(def, FINE)
	w.suggest()
	w.set_resolution(COARSE)
	assert_lte(w.nodes.size(), w.node_cap())
	for n in w.nodes:
		assert_true(w.has_cell(n))


func test_suggest_with_enchantments_leaves_room_for_them() -> void:
	var known: Array[Enchantment] = []
	for f in ["kindle", "glow", "keen", "ward", "bastion"]:
		known.append(load("res://enchantments/patterns/%s.tres" % f))
	for id in ["lute", "chest", "chalice"]:
		var def: EnchantableItemDefinition = load(CATALOGUE_DIR + id + ".tres")
		var plain := Weaver.new(def, EVEN)
		plain.suggest()
		var fitted := Weaver.new(def, EVEN)
		fitted.suggest(known)
		assert_eq(fitted.nodes.size(), fitted.node_cap())
		var plain_score := SuggestFit.new(plain, known).score_with(Vector2i(9999, 9999))
		var fitted_score := SuggestFit.new(fitted, known).score_with(Vector2i(9999, 9999))
		assert_gte(fitted_score, plain_score, "%s: scored Suggest fits at least as well" % id)
