class_name SuggestFit
extends RefCounted
## Scores magic node spots for weaving's Suggest by the enchantments that would fit around them.
## Every way each enchantment's shape fits inside the item is listed once. An enchantment scores
## the share of its nodes that sit within REACH steps of a magic node, in its best way that no
## magic node blocks; a weave's score adds those up. Adding nodes one at a time keeps the scoring
## incremental, so Suggest stays quick at Fine.

## How near an enchantment node must be to a magic node to count as served
const REACH := 2
## A cell no item reaches, to score the weave as it stands
const NO_CELL := Vector2i(1 << 20, 1 << 20)

## Each way a shape fits: {enchantment: its index, nodes: its node cells, footprint: its cells}
var _ways: Array[Dictionary] = []
var _enchantment_count := 0
## Cell -> indices of the ways with an enchantment node there (once per node)
var _ways_by_node_cell: Dictionary[Vector2i, Array] = {}
## Cell -> indices of the ways whose footprint covers it
var _ways_by_footprint_cell: Dictionary[Vector2i, Array] = {}
## Cells within REACH of a placed magic node
var _served: Dictionary[Vector2i, bool] = {}
## Per way: how many of its nodes are served, and whether a magic node sits on its footprint
var _served_nodes: PackedInt32Array = []
var _blocked: PackedByteArray = []


func _init(weaver: Weaver, enchantments: Array[Enchantment]) -> void:
	_enchantment_count = enchantments.size()
	var cells := weaver.get_cells()
	for ei in enchantments.size():
		var e := enchantments[ei]
		for origin in cells:
			for rotation in 6:
				_add_way(weaver, ei, e, origin, rotation)
	_served_nodes.resize(_ways.size())
	_blocked.resize(_ways.size())
	for n in weaver.nodes:
		add_node(n)


## Whether every enchantment already has a way with all its nodes served
func is_full() -> bool:
	return score_with(NO_CELL) >= _enchantment_count


## The cells of one fully served way for each enchantment that has one. Nodes placed after
## Suggest stops scoring stay off them, so the room it found isn't taken away again.
func kept_cells() -> Dictionary[Vector2i, bool]:
	var out: Dictionary[Vector2i, bool] = {}
	var done: Dictionary[int, bool] = {}
	for w in _ways.size():
		var way: Dictionary = _ways[w]
		if _blocked[w] or done.has(way.enchantment) or _served_nodes[w] < way.nodes.size():
			continue
		done[way.enchantment] = true
		for c: Vector2i in way.footprint:
			out[c] = true
	return out


## The weave's score if a magic node were added in `cell`
func score_with(cell: Vector2i) -> float:
	var extra: Dictionary[int, int] = {}
	for c in _ball(cell):
		if _served.has(c):
			continue
		for w: int in _ways_by_node_cell.get(c, []):
			extra[w] = extra.get(w, 0) + 1
	var newly_blocked: Dictionary[int, bool] = {}
	for w: int in _ways_by_footprint_cell.get(cell, []):
		newly_blocked[w] = true
	var best := PackedFloat32Array()
	best.resize(_enchantment_count)
	for w in _ways.size():
		if _blocked[w] or newly_blocked.has(w):
			continue
		var way: Dictionary = _ways[w]
		var share: float = float(_served_nodes[w] + extra.get(w, 0)) / way.nodes.size()
		if share > best[way.enchantment]:
			best[way.enchantment] = share
	var total := 0.0
	for b in best:
		total += b
	return total


## Records a magic node added in `cell`
func add_node(cell: Vector2i) -> void:
	for c in _ball(cell):
		if _served.has(c):
			continue
		_served[c] = true
		for w: int in _ways_by_node_cell.get(c, []):
			_served_nodes[w] += 1
	for w: int in _ways_by_footprint_cell.get(cell, []):
		_blocked[w] = 1


func _add_way(weaver: Weaver, ei: int, e: Enchantment, origin: Vector2i, rotation: int) -> void:
	var footprint := InscriptionBoard.shape_footprint(e, origin, rotation)
	var seen: Dictionary[Vector2i, bool] = {}
	for c in footprint:
		if not weaver.has_cell(c) or seen.has(c):
			return
		seen[c] = true
	var node_cells: Array[Vector2i] = []
	for n in e.nodes:
		node_cells.append(origin + Hex.rotate(n.offset, rotation))
	var w := _ways.size()
	_ways.append({"enchantment": ei, "nodes": node_cells, "footprint": seen.keys()})
	for c in node_cells:
		if not _ways_by_node_cell.has(c):
			_ways_by_node_cell[c] = []
		_ways_by_node_cell[c].append(w)
	for c in seen:
		if not _ways_by_footprint_cell.has(c):
			_ways_by_footprint_cell[c] = []
		_ways_by_footprint_cell[c].append(w)


func _ball(centre: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for dq in range(-REACH, REACH + 1):
		for dr in range(maxi(-REACH, -dq - REACH), mini(REACH, -dq + REACH) + 1):
			out.append(centre + Vector2i(dq, dr))
	return out
