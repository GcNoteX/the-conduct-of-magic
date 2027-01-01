@tool
class_name StoryRecipes
extends RefCounted

## Works out whether what people ask for can be made in this town, and how: who sells the item,
## which reagents it takes, and where the enchantment is learned. Answers are kept, because
## trying every row of reagents takes a while.

## Solved designs by essence and wish, kept for as long as the tool is open. Null is "can't be".
static var _designs: Dictionary[String, EnchantingDesign] = {}

var world: StoryWorld


func _init(new_world: StoryWorld) -> void:
	world = new_world


## Why nobody could bring this, or "" if they can
func problem_with(wanted: WantedGoods) -> String:
	if wanted.goods == null and wanted.wish == null:
		return "It doesn’t say what is asked for."
	if wanted.wish != null:
		var problem := _problem_with_wish(wanted.wish)
		if not problem.is_empty():
			return problem
	var items := items_for(wanted)
	if items.is_empty():
		return _missing_item(wanted)
	if wanted.goods != null:
		var stacks := ceili(wanted.count / float(wanted.goods.stack))
		if stacks * wanted.goods.slots > TownBag.SLOTS:
			return "%d won’t fit in the bag." % wanted.count
	if wanted.wish != null and how_to_make(wanted).is_empty():
		return "Nobody can make this. No row of reagents gives %s." % wanted.describe().to_lower()
	return ""


## Something that will do, ready to put in a bag, or null
func example_of(wanted: WantedGoods) -> CarriedGoods:
	if wanted.wish == null:
		var items := items_for(wanted)
		return CarriedGoods.create(items[0], wanted.count) if not items.is_empty() else null
	var made := how_to_make(wanted)
	if made.is_empty():
		return null
	var out := CarriedGoods.create(made[0])
	out.design = made[1]
	return out


## One way to make it, as [item, design], or nothing
func how_to_make(wanted: WantedGoods) -> Array[Resource]:
	var reagents := reagents_sold()
	for goods in items_for(wanted):
		if goods.essence == null:
			continue
		var design := _design(goods.essence, wanted.wish, reagents)
		if design != null:
			return [goods, design]
	return []


## A way to make it in words, such as "Iron ring, with ruby and sapphire"
func describe_making(wanted: WantedGoods) -> String:
	var made := how_to_make(wanted)
	if made.is_empty():
		return ""
	var names: PackedStringArray = []
	for reagent: ReagentDefinition in made[1].reagents:
		names.append(reagent.display_name.to_lower())
	return "%s, with %s" % [made[0].display_name, " and ".join(names)]


## Every item on sale that will do before enchanting, cheapest first
func items_for(wanted: WantedGoods) -> Array[GoodsDefinition]:
	var lines: Array[StockLine] = []
	for place in world.town.places:
		for line in place.stock:
			var essence: EssenceDefinition = wanted.wish.essence if wanted.wish != null else null
			if line.goods == null or (essence != null and line.goods.essence != essence):
				continue
			if wanted.is_right_kind(line.goods):
				lines.append(line)
	lines.sort_custom(func(a: StockLine, b: StockLine) -> bool: return a.price < b.price)
	var out: Array[GoodsDefinition] = []
	for line in lines:
		if line.goods not in out:
			out.append(line.goods)
	return out


func is_taught(shape: EnchantmentShape) -> bool:
	return shape in world.town.start_shapes or not teachers(shape).is_empty()


## The places and quests that teach an enchantment
func teachers(shape: EnchantmentShape) -> Array[Resource]:
	var out: Array[Resource] = []
	for place in world.town.places:
		if place.lessons.any(func(l: LessonDefinition) -> bool: return l.shape == shape):
			out.append(place)
	for quest in world.town.quests:
		for step in quest.steps:
			if step.choices.any(func(c: QuestChoice) -> bool: return c.teaches == shape):
				out.append(quest)
	return out


func reagents_sold() -> Array[ReagentDefinition]:
	var out: Array[ReagentDefinition] = []
	for place in world.town.places:
		for line in place.stock:
			if line.goods != null and line.goods.reagent != null:
				if line.goods.reagent not in out:
					out.append(line.goods.reagent)
	return out


func _problem_with_wish(wish: EnchantingWish) -> String:
	if wish.wanted.is_empty() and wish.heat == EnchantingWish.Heat.ANY:
		return "It doesn’t say which enchantment."
	for shape in wish.wanted:
		if not is_taught(shape):
			return "Nobody teaches %s." % shape.display_name
	return ""


func _missing_item(wanted: WantedGoods) -> String:
	if wanted.goods != null:
		var essence: EssenceDefinition = wanted.wish.essence if wanted.wish != null else null
		if essence != null and wanted.goods.essence != essence:
			var words := [wanted.goods.display_name, essence.display_name.to_lower()]
			return "%s isn’t made of %s." % words
		var is_single := wanted.goods.stack == 1
		var name := wanted.goods.counted(1) if is_single else wanted.goods.display_name.to_lower()
		return "Nobody sells %s." % name
	return "Nobody sells anything that would do."


func _design(
	essence: EssenceDefinition, wish: EnchantingWish, reagents: Array[ReagentDefinition]
) -> EnchantingDesign:
	var parts: PackedStringArray = [essence.resource_path, str(wish.heat)]
	for list: Array in [wish.wanted, reagents]:
		for thing: Resource in list:
			# The time of the file, so a changed enchantment is worked out again
			var path := thing.resource_path
			parts.append("%s@%d" % [path, FileAccess.get_modified_time(path)])
	var key := "|".join(parts)
	if not _designs.has(key):
		var stock: Dictionary[ReagentDefinition, int] = {}
		for reagent in reagents:
			stock[reagent] = essence.max_reagents
		_designs[key] = DesignSolver.solve(essence, wish, stock)
	return _designs[key]
