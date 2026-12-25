class_name Weaver
extends RefCounted
## The rules of weaving one item: its cells come from its silhouette at a chosen resolution, and
## the player places magic nodes on them, up to a cap. Pure logic, no drawing, so it can be tested
## headless. to_map() turns the weave into the HexMapDefinition the inscribing board reads.
## Every check_* returns "" when allowed, or a player-facing reason when not.

## A silhouette pixel counts as the item when its alpha is at least this
const ALPHA_INSIDE := 0.5
## How many of a cell's sample points (its centre and six towards its corners) must be inside
## the silhouette for the cell to be kept
const SAMPLES_NEEDED := 4
## How far towards its corners a cell's outer sample points sit, in hex sizes
const SAMPLE_REACH := 0.55
## Magic nodes must be at least this many steps apart, so lines have room between them
const MIN_NODE_DISTANCE := 2
## Suggest stops rewarding distance between nodes past this many steps
const SPREAD_DISTANCE := 4
## How much the roomy-spot score counts when Suggest also scores enchantments: just enough to
## break ties
const SPREAD_WEIGHT := 0.01
## Suggest scores at most about this many free cells for each node it places
## How much randomness a retried Suggest adds to each spot's score
const JITTER := 0.5
## The most layouts a checked Suggest tries before keeping the one that carved the most
const CARVE_TRIES := 12
const SUGGEST_SAMPLE := 120

var definition: EnchantableItemDefinition
var resolution: WeaveResolution
## Magic node cells, in the order they were placed
var nodes: Array[Vector2i] = []

var _cells: Dictionary[Vector2i, bool] = {}
var _origin := Vector2.ZERO
var _hex_size := 0.0


func _init(def: EnchantableItemDefinition, res: WeaveResolution) -> void:
	definition = def
	set_resolution(res)


## Rebuilds the cells at a new resolution. Nodes that are no longer allowed are dropped.
func set_resolution(res: WeaveResolution) -> void:
	resolution = res
	var grid := cells_from_silhouette(definition.silhouette.get_image(), res.cells_along)
	_cells.clear()
	for c: Vector2i in grid.cells:
		_cells[c] = true
	_origin = grid.origin
	_hex_size = grid.hex_size
	var kept := nodes.duplicate()
	nodes.clear()
	for n in kept:
		if check_node(n) == "":
			nodes.append(n)


func get_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	out.assign(_cells.keys())
	return out


func has_cell(c: Vector2i) -> bool:
	return _cells.has(c)


## The most magic nodes this weave can hold
func node_cap() -> int:
	return definition.node_cap + resolution.extra_nodes


## Where the centre of axial cell (0, 0) sits on the silhouette, in its pixels
func origin() -> Vector2:
	return _origin


## The hex size (centre to corner) in silhouette pixels
func hex_size() -> float:
	return _hex_size


## Whether a magic node can go in `cell`
func check_node(cell: Vector2i) -> String:
	if not _cells.has(cell):
		return "Magic nodes go on the item's cells."
	if cell in nodes:
		return "There's already a magic node here."
	if nodes.size() >= node_cap():
		return "This weave holds %d magic nodes. Remove one first." % node_cap()
	for n in nodes:
		if Hex.distance(n, cell) < MIN_NODE_DISTANCE:
			return "Too close to another magic node. Leave a cell between them."
	return ""


## Adds a magic node in `cell`, or removes the one there; returns why not, or ""
func toggle(cell: Vector2i) -> String:
	if cell in nodes:
		nodes.erase(cell)
		return ""
	var reason := check_node(cell)
	if reason == "":
		nodes.append(cell)
	return reason


func clear() -> void:
	nodes.clear()


## Fills the free node slots, one at a time, with the best spot left. With `enchantments`, the
## best spot is the one that lets the most of them sit with every node near a magic node (see
## SuggestFit); without, or on a tie, it's the roomiest spot (see _spread_score). With `jitter`,
## each score gets a little randomness, so a retry can find another layout.
func suggest(enchantments: Array[Enchantment] = [], jitter: RandomNumberGenerator = null) -> void:
	var fit := SuggestFit.new(self, enchantments) if not enchantments.is_empty() else null
	var order := get_cells()
	order.sort()
	var kept: Dictionary[Vector2i, bool] = {}
	while nodes.size() < node_cap():
		if fit and fit.is_full():
			# Every enchantment has room: spread the rest, keeping off that room
			kept = fit.kept_cells()
			fit = null
		var free: Array[Vector2i] = []
		for c in order:
			if check_node(c) == "" and not kept.has(c):
				free.append(c)
		if free.is_empty() and not kept.is_empty():
			kept.clear()
			continue
		# Scoring every cell is slow on big maps, so score an even sample of them
		var step := maxi(1, free.size() / SUGGEST_SAMPLE) if fit else 1
		var best := Vector2i.ZERO
		var best_score := -INF
		for i in range(0, free.size(), step):
			var c := free[i]
			var score := _spread_score(c) * (SPREAD_WEIGHT if fit else 1.0)
			if fit:
				score += fit.score_with(c)
			if jitter:
				score += jitter.randf() * JITTER
			if score > best_score:
				best_score = score
				best = c
		if best_score == -INF:
			return
		nodes.append(best)
		if fit:
			fit.add_node(best)


## Suggest, checked by carving: fills the free slots as suggest() does, then carves
## `enchantments` on a copy of the item, with plenty of each of `materials`, to see whether they
## all fit with their lines. If some don't, it tries again with a little randomness, up to `tries`
## layouts, and keeps the one that carved the most. Returns how many of them that layout carved.
## The carving is greedy (see AutoCarver), so falling short means it found no way, not that none
## exists.
func suggest_checked(
	enchantments: Array[Enchantment],
	materials: Array[EnchantmentMaterialDefinition],
	rng: RandomNumberGenerator,
	tries: int = CARVE_TRIES,
) -> int:
	var start := nodes.duplicate()
	var best_nodes := start
	var best := -1
	for t in tries:
		nodes = start.duplicate()
		suggest(enchantments, rng if t > 0 else null)
		var carved := trial_carve(enchantments, materials)
		if carved > best:
			best = carved
			best_nodes = nodes.duplicate()
		if best == enchantments.size():
			break
	nodes = best_nodes
	return best


## How many of `enchantments` carve on a copy of the item woven as it is now, with plenty of
## each of `materials`, in the best order found
func trial_carve(
	enchantments: Array[Enchantment], materials: Array[EnchantmentMaterialDefinition]
) -> int:
	var inst := ItemInstance.new()
	inst.id = &"trial"
	inst.definition = definition
	inst.woven_map = to_map()
	return AutoCarver.best_order(inst, enchantments, materials).size()


## Whether the weave can be sealed now
func check_seal() -> String:
	if _cells.is_empty():
		return "This item has no cells at this resolution."
	if nodes.is_empty():
		return "Place at least one magic node."
	return ""


## The map this weave makes: its cells, its magic nodes with the item's rune, and where the
## silhouette sits under them
func to_map() -> HexMapDefinition:
	var map := HexMapDefinition.new()
	map.map_name = "%s (%s)" % [definition.display_name, resolution.display_name]
	map.layout = HexMapDefinition.layout_from_cells(get_cells(), nodes)
	map.resolution_name = resolution.display_name
	map.backdrop = definition.silhouette
	map.backdrop_origin = _origin
	map.backdrop_hex_size = _hex_size
	var edge: Array[RuneSet] = []
	var harvest: Array[RuneSet] = []
	for i in map.get_magic_nodes().size():
		edge.append(_one_rune())
		harvest.append(_one_rune())
	map.magic_edge_runes = edge
	map.magic_harvest_runes = harvest
	return map


## The hex cells of a silhouette at `cells_along` cells along its longest side, as
## {cells: Array[Vector2i], origin: Vector2, hex_size: float}. Only the largest connected group
## of cells is kept, so the map never has loose clumps. Every cell sits at column 0 or more and
## row 0 or more in odd-r offset coordinates.
static func cells_from_silhouette(img: Image, cells_along: float) -> Dictionary:
	var w := float(img.get_width())
	var h := float(img.get_height())
	var s := w / (cells_along * Hex.SQRT3) if w >= h else h / (cells_along * 1.5)
	var step_x := s * Hex.SQRT3
	var step_y := s * 1.5
	var n_cols := ceili(w / step_x) + 2
	var n_rows := ceili(h / step_y) + 2
	var x0 := (w - (n_cols - 0.5) * step_x) / 2.0 + step_x / 2.0
	var y0 := (h - (n_rows - 1) * step_y) / 2.0
	var found: Array[Vector2i] = []  ## Grid (col, row) of kept cells
	for row in n_rows:
		for col in n_cols:
			var centre := Vector2(x0 + step_x * (col + 0.5 * (row & 1)), y0 + step_y * row)
			if _inside_count(img, centre, s) >= SAMPLES_NEEDED:
				found.append(Vector2i(col, row))
	var by_axial: Dictionary[Vector2i, Vector2i] = {}
	for g in found:
		by_axial[Hex.offset_to_axial(g.x, g.y)] = g
	var group := _largest_group(by_axial.keys())
	if group.is_empty():
		return {"cells": [] as Array[Vector2i], "origin": Vector2.ZERO, "hex_size": s}
	# Shift the grid so the cells start at column 0 and row 0. Rows move by an even number so
	# odd rows stay odd.
	var min_col := 1 << 30
	var min_row := 1 << 30
	for a in group:
		min_row = mini(min_row, by_axial[a].y)
	min_row -= min_row % 2
	for a in group:
		min_col = mini(min_col, by_axial[a].x)
	var cells: Array[Vector2i] = []
	for a in group:
		var g := by_axial[a]
		cells.append(Hex.offset_to_axial(g.x - min_col, g.y - min_row))
	var origin := Vector2(x0 + step_x * min_col, y0 + step_y * min_row)
	return {"cells": cells, "origin": origin, "hex_size": s}


static func _inside_count(img: Image, centre: Vector2, s: float) -> int:
	var points: Array[Vector2] = [centre]
	for i in 6:
		var angle := deg_to_rad(60.0 * i - 30.0)
		points.append(centre + Vector2(cos(angle), sin(angle)) * s * SAMPLE_REACH)
	var count := 0
	for p in points:
		var x := floori(p.x)
		var y := floori(p.y)
		if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
			continue
		if img.get_pixel(x, y).a >= ALPHA_INSIDE:
			count += 1
	return count


static func _largest_group(cells: Array) -> Array[Vector2i]:
	var left: Dictionary[Vector2i, bool] = {}
	for c: Vector2i in cells:
		left[c] = true
	var best: Array[Vector2i] = []
	var starts: Array[Vector2i] = []
	starts.assign(cells)
	starts.sort()
	for start in starts:
		if not left.has(start):
			continue
		var group: Array[Vector2i] = []
		var todo: Array[Vector2i] = [start]
		left.erase(start)
		while not todo.is_empty():
			var c: Vector2i = todo.pop_back()
			group.append(c)
			for n in Hex.neighbours(c):
				if left.has(n):
					left.erase(n)
					todo.append(n)
		if group.size() > best.size():
			best = group
	return best


## How good a spot `c` is for the next suggested node. Room matters most: enchantments sit
## around magic nodes, so a node at a thin tip is hard to use. Then distance from the other nodes,
## up to a point, and then closeness to the item's middle.
func _spread_score(c: Vector2i) -> float:
	var room := 0
	for d in range(-2, 3):
		for e in range(maxi(-2, -d - 2), mini(2, -d + 2) + 1):
			if _cells.has(c + Vector2i(d, e)):
				room += 1
	var nearest := SPREAD_DISTANCE
	for n in nodes:
		nearest = mini(nearest, Hex.distance(n, c))
	var middle := Hex.to_pixel(c, 1.0).distance_to(_centroid())
	return room + 1.5 * nearest - 0.05 * middle


func _centroid() -> Vector2:
	var sum := Vector2.ZERO
	for c in _cells:
		sum += Hex.to_pixel(c, 1.0)
	return sum / maxf(_cells.size(), 1.0)


func _one_rune() -> RuneSet:
	var r := RuneSet.new()
	match definition.weave_rune:
		RuneSet.Rune.WATER:
			r.water = 1
		RuneSet.Rune.FIRE:
			r.fire = 1
		RuneSet.Rune.WIND:
			r.wind = 1
		_:
			r.stone = 1
	return r
