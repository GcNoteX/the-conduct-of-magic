@tool
class_name EnchantingBoard
extends RefCounted

## Every rule of enchanting one item: inserting reagents, drawing threads, and finished
## enchantments waking up. It knows nothing about the screen or who owns the reagents.

signal changed
## Something the player should be told
signal announced(text: String)
signal completed(enchantment: PlacedEnchantment)

var essence: EssenceDefinition
## The enchantments that can wake up, usually the ones the player knows
var known: Array[EnchantmentShape] = []
var reagents: Array[ReagentDefinition] = []
var placed: Array[PlacedEnchantment] = []
## Plain threads that aren't part of a finished enchantment
var threads: Dictionary[Vector4i, bool] = {}
## Nodes with the wrong rune under a shape that was just drawn
var wrong_nodes: Array[Vector2i] = []
var binding := Binding.new()


func _init(new_essence: EssenceDefinition, new_known: Array[EnchantmentShape]) -> void:
	essence = new_essence
	known = new_known


## Starts from something that was enchanted before, just as it was left
func reopen(design: EnchantingDesign) -> void:
	reagents = design.reagents.duplicate()
	threads.clear()
	placed.clear()
	_regrow()
	placed = design.placed.duplicate()
	for t in design.threads:
		if Binding.thread_ends(t).all(func(c: Vector2i) -> bool: return binding.nodes.has(c)):
			threads[t] = true
	changed.emit()


func can_insert() -> bool:
	return reagents.size() < essence.max_reagents


func insert(reagent: ReagentDefinition) -> void:
	if can_insert():
		reagents.append(reagent)
		_regrow()


func take_out(index: int) -> void:
	reagents.remove_at(index)
	_regrow()


## Draws a thread between neighbouring nodes. Returns false if it can't go there or already does.
func draw_thread(a: Vector2i, b: Vector2i) -> bool:
	var t := Binding.thread(a, b)
	if Hex.distance(a, b) != 1 or not binding.nodes.has(a) or not binding.nodes.has(b):
		return false
	if threads.has(t) or claimed().has(t):
		return false
	threads[t] = true
	wrong_nodes.clear()
	changed.emit()
	return true


func erase_thread(t: Vector4i) -> void:
	if threads.erase(t):
		wrong_nodes.clear()
		changed.emit()


func clear_threads() -> void:
	threads.clear()
	wrong_nodes.clear()
	changed.emit()


## Takes a finished enchantment off the binding, threads and all
func remove(enchantment: PlacedEnchantment) -> void:
	placed.erase(enchantment)
	wrong_nodes.clear()
	changed.emit()


## Wakes up every shape that is completely drawn, called when the player lifts the pen at `from`.
## The largest wins and takes in any smaller one inside it. `explains` points out wrong runes
## when nothing woke up; it is off while the player is still part way through a shape.
func settle(from: Vector2i, explains: bool = true) -> void:
	var news: PackedStringArray = []
	while true:
		var found := _largest_drawn()
		if found == null:
			break
		var inside := _inside(found)
		for p in inside:
			placed.erase(p)
		for t in found.threads():
			threads.erase(t)
		placed.append(found)
		completed.emit(found)
		if inside.is_empty():
			news.append("%s is complete." % found.shape.display_name)
		else:
			news.append("%s became %s." % [inside[0].shape.display_name, found.shape.display_name])
	wrong_nodes.clear()
	if news.is_empty():
		if explains:
			_explain_near_miss(from)
	else:
		announced.emit(" ".join(news))
	changed.emit()


## Threads that belong to finished enchantments
func claimed() -> Dictionary[Vector4i, bool]:
	var out: Dictionary[Vector4i, bool] = {}
	for p in placed:
		for t in p.threads():
			out[t] = true
	return out


## Every well of an element, as its three cells, mapped to whether it is lit
func wells(element: NodeType) -> Dictionary[PackedVector2Array, bool]:
	var active: Dictionary[Vector2i, bool] = {}
	for t: Vector4i in threads.keys() + claimed().keys():
		for cell in Binding.thread_ends(t):
			active[cell] = true
	var out: Dictionary[PackedVector2Array, bool] = {}
	for triangle in binding.triangles():
		var corners := Array(triangle).map(func(p: Vector2) -> Vector2i: return Vector2i(p))
		if corners.any(func(c: Vector2i) -> bool: return binding.nodes[c] == element):
			out[triangle] = corners.all(func(c: Vector2i) -> bool: return active.has(c))
	return out


func lit_wells(element: NodeType) -> int:
	return wells(element).values().count(true)


## The traits the item would come out with now
func traits() -> Array[TraitRule]:
	return essence.traits.filter(
		func(t: TraitRule) -> bool: return lit_wells(t.element) >= t.wells_needed
	)


func can_enchant() -> bool:
	return not placed.is_empty()


func to_design() -> EnchantingDesign:
	var out := EnchantingDesign.new()
	out.essence = essence
	out.reagents = reagents.duplicate()
	out.placed = placed.duplicate()
	out.traits = traits()
	out.threads = threads.keys()
	return out


func _regrow() -> void:
	binding = Binding.grown(essence, reagents)
	wrong_nodes.clear()
	# Enchantments that no longer match fall back to plain threads where their nodes remain
	var lost: PackedStringArray = []
	for p: PlacedEnchantment in placed.duplicate():
		if p.matches(binding.nodes):
			continue
		lost.append(p.shape.display_name)
		placed.erase(p)
		for t in p.threads():
			threads[t] = true
	for t: Vector4i in threads.keys():
		for cell in Binding.thread_ends(t):
			if not binding.nodes.has(cell):
				threads.erase(t)
	if not threads.is_empty():
		settle(Binding.thread_ends(threads.keys()[0])[0])
	if not lost.is_empty():
		announced.emit("%s no longer fits, so it went back to plain threads." % " and ".join(lost))
	changed.emit()


func _largest_drawn() -> PlacedEnchantment:
	var best: PlacedEnchantment = null
	for shape in known:
		if best != null and shape.links.size() <= best.shape.links.size():
			continue
		for p in placements(shape, true):
			if _is_drawn(p):
				best = p
				break
	return best


## Every way a shape can lie on the binding. With `typed` off, only its outline has to fit.
func placements(shape: EnchantmentShape, typed: bool) -> Array[PlacedEnchantment]:
	var out: Array[PlacedEnchantment] = []
	var seen: Dictionary[Array, bool] = {}
	for turn in EnchantmentShape.TURNS:
		var cells := shape.turned(turn)
		for node in binding.nodes:
			var origin := node - cells[0]
			if not _fits(shape, cells, origin, typed):
				continue
			var p := PlacedEnchantment.create(shape, turn, origin)
			var lines := p.threads()
			lines.sort()
			if not seen.has(lines):
				seen[lines] = true
				out.append(p)
	return out


func _fits(shape: EnchantmentShape, cells: Array[Vector2i], origin: Vector2i, typed: bool) -> bool:
	for i in cells.size():
		var node: NodeType = binding.nodes.get(cells[i] + origin)
		if node == null or (typed and not shape.accepts(i, node)):
			return false
	return true


## Whether all its threads are drawn, at least one of them plain, taking in only whole enchantments
func _is_drawn(p: PlacedEnchantment) -> bool:
	var mine := claimed()
	var fresh := false
	for t in p.threads():
		if threads.has(t):
			fresh = true
		elif not mine.has(t):
			return false
	if not fresh:
		return false
	var lines := p.threads()
	for other in placed:
		var shared := other.threads().filter(func(t: Vector4i) -> bool: return t in lines)
		if not shared.is_empty() and shared.size() < other.shape.links.size():
			return false
	return true


func _inside(p: PlacedEnchantment) -> Array[PlacedEnchantment]:
	var lines := p.threads()
	return placed.filter(
		func(other: PlacedEnchantment) -> bool:
			return other.threads().any(func(t: Vector4i) -> bool: return t in lines)
	)


## If what was just drawn has the outline of a known shape, points out the wrong runes
func _explain_near_miss(from: Vector2i) -> void:
	var drawn := _connected_threads(from)
	if drawn.is_empty():
		return
	for shape in known:
		if shape.links.size() != drawn.size():
			continue
		for p in placements(shape, false):
			if not p.threads().all(func(t: Vector4i) -> bool: return drawn.has(t)):
				continue
			var cells := p.cells()
			for i in cells.size():
				if not shape.accepts(i, binding.nodes[cells[i]]):
					wrong_nodes.append(cells[i])
			announced.emit(
				(
					"That is the shape of %s, but the circled %s."
					% [
						shape.display_name,
						(
							"nodes have the wrong runes"
							if wrong_nodes.size() > 1
							else "node has the wrong rune"
						)
					]
				)
			)
			return


func _connected_threads(from: Vector2i) -> Dictionary[Vector4i, bool]:
	var reached: Dictionary[Vector2i, bool] = {from: true}
	var out: Dictionary[Vector4i, bool] = {}
	var grew := true
	while grew:
		grew = false
		for t in threads:
			var ends := Binding.thread_ends(t)
			if out.has(t) or not (reached.has(ends[0]) or reached.has(ends[1])):
				continue
			out[t] = true
			reached[ends[0]] = true
			reached[ends[1]] = true
			grew = true
	return out
