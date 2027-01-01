@tool
class_name ContentProblems
extends RefCounted

## Looks a draft over and says what is wrong or odd about it, worst first

const LONGEST_NAME := 18
const MANY_ORDERS := 700
## Two colours closer than this are hard to tell apart on the board
const SAME_COLOUR := 0.16
const DARK := 0.25


## Everything about one draft. `study` may be null while the search is still going.
static func of(
	item: WorkshopItem, library: WorkshopLibrary, study: ContentStudy
) -> Array[WorkshopProblem]:
	var out: Array[WorkshopProblem] = []
	_check_name(item, library, out)
	if item.changed_outside() and item.is_changed():
		_warn(out, "Its file was changed somewhere else since it was opened. Saving replaces that.")
	match item.kind:
		WorkshopItem.Kind.ENCHANTMENT:
			_check_shape(item, library, study, out)
		WorkshopItem.Kind.REAGENT:
			_check_reagent(item, library, study, out)
		WorkshopItem.Kind.ESSENCE:
			_check_essence(item, library, out)
	out.sort_custom(func(a: WorkshopProblem, b: WorkshopProblem) -> bool: return a.level < b.level)
	return out


static func can_be_saved(item: WorkshopItem, library: WorkshopLibrary) -> bool:
	return (
		item.deleted
		or not of(item, library, null).any(
			func(p: WorkshopProblem) -> bool: return p.level == WorkshopProblem.Level.STOP
		)
	)


## Whether a reagent has everything it needs to grow
static func can_grow(reagent: ReagentDefinition) -> bool:
	return reagent.growth != null and _unset(reagent.growth).is_empty()


## Whether an essence's rules have everything they need
static func can_apply(essence: EssenceDefinition) -> bool:
	return (
		essence.max_reagents > 0
		and essence.rules.all(
			func(r: EssenceRule) -> bool: return r != null and _unset(r).is_empty()
		)
		and essence.traits.all(func(t: TraitRule) -> bool: return t != null and t.element != null)
	)


static func _check_name(
	item: WorkshopItem, library: WorkshopLibrary, out: Array[WorkshopProblem]
) -> void:
	var name: String = item.draft.display_name.strip_edges()
	if name.is_empty():
		_stop(out, "It needs a name.")
		return
	for other in library.of_kind(item.kind):
		if other != item and other.draft.display_name.strip_edges().nocasecmp_to(name) == 0:
			_warn(out, "There is already one called %s." % name)
	if name.length() > LONGEST_NAME:
		_note(out, "The name is long. It may not fit on its card.")
	if (item.draft.summary as String).strip_edges().is_empty():
		_warn(out, "It has no description yet. Players read that to know what it does.")


static func _check_shape(
	item: WorkshopItem, library: WorkshopLibrary, study: ContentStudy, out: Array[WorkshopProblem]
) -> void:
	var shape: EnchantmentShape = item.draft
	if shape.links.is_empty():
		_stop(out, "Nothing is drawn yet.")
		return
	if shape.link_art == null or shape.end_art == null or shape.frame_art.is_empty():
		_stop(out, "It needs a line style.")
	if not ShapeEditing.is_one_piece(shape):
		_warn(out, "It is in separate pieces. They all have to be drawn before it wakes up.")
	_compare(shape, library, out)
	if shape.colour.get_luminance() < DARK:
		_note(out, "Its colour is dark, so it may be hard to see on the board.")
	if study != null:
		_check_makeable(shape, study, out)
	if item.is_new() or item.saved == null:
		_note(out, "Nobody teaches it yet. Players can use it once a place or a quest does.")
	elif TownUses.lessons(library.town, item.saved).is_empty():
		_note(out, "Nobody in town teaches it, so players can’t use it.")
	if item.worth == 0:
		_note(out, "Stalls pay nothing extra for it yet.")


static func _compare(
	shape: EnchantmentShape, library: WorkshopLibrary, out: Array[WorkshopProblem]
) -> void:
	var outline: PackedStringArray = []
	var inside: PackedStringArray = []
	var around: PackedStringArray = []
	var coloured: PackedStringArray = []
	for other in library.shapes():
		if other == shape or other.links.is_empty():
			continue
		if ShapeCompare.same(shape, other):
			_warn(
				out,
				(
					"It is the same shape as %s, turned or flipped. Only one of them can wake up."
					% other.display_name
				)
			)
		elif ShapeCompare.same(shape, other, false):
			outline.append(other.display_name)
		elif ShapeCompare.contains(shape, other):
			inside.append(other.display_name)
		elif ShapeCompare.contains(other, shape):
			around.append(other.display_name)
		if _colour_gap(shape.colour, other.colour) < SAME_COLOUR:
			coloured.append(other.display_name)
	if not outline.is_empty():
		_note(out, "It has the outline of %s with other nodes." % PlainWords.list(outline))
	if not inside.is_empty():
		_note(out, "Finishing it takes in %s, which it contains." % PlainWords.list(inside))
	if not around.is_empty():
		_note(out, "It is part of %s. Finishing that takes it in." % PlainWords.list(around))
	if not coloured.is_empty():
		_note(out, "Its colour is close to %s." % PlainWords.list(coloured))


static func _check_makeable(
	shape: EnchantmentShape, study: ContentStudy, out: Array[WorkshopProblem]
) -> void:
	var known := study.find_shape(shape)
	if known == null:
		return
	var orders := study.working(known)
	if orders.is_empty():
		_warn(out, "No reagents can make it, on any essence.")
	elif ContentStudy.cheapest(orders) == null:
		_warn(out, "It can only be made with reagents nobody sells.")


static func _check_reagent(
	item: WorkshopItem, library: WorkshopLibrary, study: ContentStudy, out: Array[WorkshopProblem]
) -> void:
	var reagent: ReagentDefinition = item.draft
	if reagent.growth == null:
		_stop(out, "Pick how it grows.")
		return
	for field in _unset(reagent.growth):
		_stop(out, "Pick a node for “%s”." % PlainWords.of_field(field))
	if reagent.icon == null:
		_warn(out, "It has no picture.")
	for other in library.reagents():
		if other == reagent:
			continue
		if ContentSignature.of(other.growth) == ContentSignature.of(reagent.growth):
			_warn(out, "It grows exactly like %s." % other.display_name)
	if study != null and reagent in study.reagents and can_grow(reagent):
		if not study.shapes.any(_uses(study, reagent)):
			_warn(out, "No enchantment needs it.")
	if TownUses.sellers(library.town, reagent.id).is_empty():
		_note(out, "Nobody in town sells it.")


static func _uses(study: ContentStudy, reagent: ReagentDefinition) -> Callable:
	return func(shape: EnchantmentShape) -> bool: return study.is_useful(reagent, shape)


static func _check_essence(
	item: WorkshopItem, library: WorkshopLibrary, out: Array[WorkshopProblem]
) -> void:
	var essence: EssenceDefinition = item.draft
	for rule in essence.rules:
		for field in _unset(rule):
			_stop(out, "Pick a node for “%s”." % PlainWords.of_field(field))
	for t in essence.traits:
		if t.element == null:
			_stop(out, "Pick which node lights up for %s." % t.display_name)
		if t.display_name.strip_edges().is_empty():
			_stop(out, "The trait needs a name.")
	_check_numbers(essence, out)
	var orders := 0
	for length in range(1, essence.max_reagents + 1):
		orders += roundi(pow(library.reagents().size(), length))
	if orders > MANY_ORDERS:
		_warn(
			out,
			(
				"That makes %s orders of reagents. It will be hard to balance, and slow to check."
				% CandlelitStyles.number(orders)
			)
		)
	if TownUses.goods_of(essence.id).is_empty():
		_note(out, "Nothing in town is made of it yet.")


## The description is written by hand, so it can fall behind the numbers
static func _check_numbers(essence: EssenceDefinition, out: Array[WorkshopProblem]) -> void:
	var numbers: Array[int] = []
	for found in RegEx.create_from_string("\\d+").search_all(essence.summary):
		numbers.append(found.get_string().to_int())
	if numbers.is_empty():
		return
	if essence.max_reagents not in numbers:
		_warn(
			out,
			"It takes up to %d reagents, but its description says otherwise." % essence.max_reagents
		)
	for t in essence.traits:
		if t.wells_needed not in numbers:
			_warn(
				out,
				(
					"%s takes %d lit triangles, but its description says otherwise."
					% [t.display_name, t.wells_needed]
				)
			)


## The node settings nobody has picked yet
static func _unset(part: Resource) -> Array[StringName]:
	return ContentSignature.fields(part).filter(
		func(field: StringName) -> bool: return part.get(field) == null
	)


static func _colour_gap(a: Color, b: Color) -> float:
	return Vector3(a.r - b.r, a.g - b.g, a.b - b.b).length()


static func _stop(out: Array[WorkshopProblem], text: String) -> void:
	out.append(WorkshopProblem.new(WorkshopProblem.Level.STOP, text))


static func _warn(out: Array[WorkshopProblem], text: String) -> void:
	out.append(WorkshopProblem.new(WorkshopProblem.Level.WARNING, text))


static func _note(out: Array[WorkshopProblem], text: String) -> void:
	out.append(WorkshopProblem.new(WorkshopProblem.Level.NOTE, text))
