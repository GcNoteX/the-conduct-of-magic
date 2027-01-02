@tool
class_name ContentStudy
extends RefCounted

## What can be made with a set of enchantments, reagents and essences. A StudyJob fills it in;
## the questions here are answered from that.

## How the three parts of how hard something is add up to 100
const RARE_POINTS := 60.0
const REAGENT_POINTS := 20.0
const THREAD_POINTS := 20.0
const MANY_THREADS := 10.0

## The enchantment it tries beside the others, or null
var focus: EnchantmentShape
var shapes: Array[EnchantmentShape] = []
var essences: Array[EssenceDefinition] = []
var reagents: Array[ReagentDefinition] = []
var orders: Array[StudiedOrder] = []
## Whether what somebody in town asked for can be made, by who asked
var wishes: Dictionary[String, bool] = {}
## Where the enchantment the study is about comes closest, when no order makes it. Null if its
## outline never fits, or if it can be made.
var closest: NearMiss


## The enchantment as the study knows it. Undo makes new copies, so it is found by its id too.
func find_shape(shape: EnchantmentShape) -> EnchantmentShape:
	if shape in shapes:
		return shape
	for other in shapes:
		if other.id == shape.id:
			return other
	return null


func find_essence(essence: EssenceDefinition) -> EssenceDefinition:
	if essence in essences:
		return essence
	for other in essences:
		if other.id == essence.id:
			return other
	return null


func on(essence: EssenceDefinition) -> Array[StudiedOrder]:
	return orders.filter(func(o: StudiedOrder) -> bool: return o.essence == essence)


## The orders that allow an enchantment, fewest reagents first and then cheapest. Leave `essence`
## out for all of them.
func working(shape: EnchantmentShape, essence: EssenceDefinition = null) -> Array[StudiedOrder]:
	var out := orders.filter(
		func(o: StudiedOrder) -> bool:
			return o.allows(shape) and (essence == null or o.essence == essence)
	)
	out.sort_custom(is_shorter)
	return out


func can_be_made(shape: EnchantmentShape) -> bool:
	return orders.any(func(o: StudiedOrder) -> bool: return o.allows(shape))


## The cheapest of some orders, or null if none of them can be bought
static func cheapest(from: Array[StudiedOrder]) -> StudiedOrder:
	var out: StudiedOrder = null
	for order in from:
		if order.cost >= 0 and (out == null or order.cost < out.cost):
			out = order
	return out


## The orders on an essence that allow both the enchantment the study is about and another one
func together(other: EnchantmentShape, essence: EssenceDefinition) -> Array[StudiedOrder]:
	var out := on(essence).filter(func(o: StudiedOrder) -> bool: return o.beside.has(other))
	out.sort_custom(is_shorter)
	return out


## How hard it is to make, from 0 to 100, or -1 if it can't be made at all. It adds up how few
## reagent orders work, how many reagents the shortest one takes, and how many threads to draw.
func hardness(shape: EnchantmentShape) -> float:
	var found := working(shape)
	if found.is_empty():
		return -1.0
	var longest := 1
	for essence in essences:
		longest = maxi(longest, essence.max_reagents)
	var rare := 1.0 - float(found.size()) / orders.size()
	var long := float(found[0].reagents.size() - 1) / maxi(1, longest - 1)
	var threads := minf(1.0, shape.links.size() / MANY_THREADS)
	return rare * RARE_POINTS + long * REAGENT_POINTS + threads * THREAD_POINTS


## Whether leaving this reagent out of some order that works would spoil it
func is_useful(reagent: ReagentDefinition, shape: EnchantmentShape) -> bool:
	var works: Dictionary[String, bool] = {}
	for order in working(shape):
		works[key_of(order.essence, order.reagents)] = true
	for order in working(shape):
		if reagent not in order.reagents:
			continue
		var without := order.reagents.filter(
			func(r: ReagentDefinition) -> bool: return r != reagent
		)
		if without.is_empty() or not works.has(key_of(order.essence, without)):
			return true
	return false


## Whether every order that works has this reagent in it
func is_needed(reagent: ReagentDefinition, shape: EnchantmentShape) -> bool:
	var found := working(shape)
	return (
		not found.is_empty()
		and found.all(func(o: StudiedOrder) -> bool: return reagent in o.reagents)
	)


## Orders that allow every enchantment, one at a time
func all_in_one() -> Array[StudiedOrder]:
	var out := orders.filter(
		func(o: StudiedOrder) -> bool:
			return not shapes.is_empty() and o.ways.size() == shapes.size()
	)
	out.sort_custom(is_shorter)
	return out


static func key_of(essence: EssenceDefinition, row: Array[ReagentDefinition]) -> String:
	var ids: PackedStringArray = [essence.id]
	for reagent in row:
		ids.append(reagent.id)
	return " ".join(ids)


## Fewer reagents first, then cheaper
static func is_shorter(a: StudiedOrder, b: StudiedOrder) -> bool:
	if a.reagents.size() != b.reagents.size():
		return a.reagents.size() < b.reagents.size()
	if a.cost != b.cost:
		return a.cost >= 0 and (b.cost < 0 or a.cost < b.cost)
	return a.describe() < b.describe()
