@tool
class_name TownUses
extends RefCounted

## Where the town and the practice use enchantments, reagents and essences. It only reads.

const GOODS := "res://town/content/goods"
const PRACTICE := "res://enchanting/practice/enchanting_practice.tscn"
const SKIPPED_FOLDERS: Array[String] = ["res://addons", "res://.godot", "res://tools"]
const SEARCHED_ENDINGS: Array[String] = ["tres", "tscn", "gd"]


## Everything in town that has to be enchanted, in the order it is set up
static func wishes(town: TownDefinition) -> Array[TownWish]:
	var out: Array[TownWish] = []
	if town == null:
		return out
	for quest in town.quests:
		for step in quest.steps:
			for choice in step.choices:
				_add_wish(out, quest.person, quest.title, choice.wanted)
	for stall in town.stalls:
		for need in stall.visitors:
			_add_wish(out, need.person, stall.display_name, need.wanted)
	for order in practice_orders():
		var practice := TownWish.new()
		practice.who = "the practice screen"
		practice.where = "Enchanting practice"
		practice.wish = order
		if order.essence != null:
			practice.essence_ids = [order.essence.id]
		out.append(practice)
	return out


## Where an enchantment is learned, each as a line of text
static func lessons(town: TownDefinition, shape: EnchantmentShape) -> PackedStringArray:
	var out: PackedStringArray = []
	if town == null or shape == null:
		return out
	if shape in town.start_shapes:
		out.append("Known from the start")
	for place in town.places:
		for lesson in place.lessons:
			if lesson.shape == shape:
				out.append("%s, for %d gold" % [place.display_name, lesson.price])
	for quest in town.quests:
		for step in quest.steps:
			for choice in step.choices:
				if choice.teaches == shape:
					out.append("The quest “%s”, by choosing “%s”" % [quest.title, choice.label])
	return out


## The lowest price of every reagent sold where the player can go from the start, by reagent id
static func prices(town: TownDefinition) -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {}
	for sale in _sales(town):
		var line: StockLine = sale.line
		if line.goods.reagent == null or not sale.place.needs_finished.is_empty():
			continue
		var id := line.goods.reagent.id
		out[id] = mini(out.get(id, line.price), line.price)
	return out


## Who sells a reagent, each as a line of text
static func sellers(town: TownDefinition, reagent_id: StringName) -> PackedStringArray:
	var out: PackedStringArray = []
	for sale in _sales(town):
		var line: StockLine = sale.line
		if line.goods.reagent == null or line.goods.reagent.id != reagent_id:
			continue
		var price := "%d gold" % line.price if line.price > 0 else "free"
		var later := "" if sale.place.needs_finished.is_empty() else ", once a quest is done"
		out.append(
			"%s: %s, %d each morning%s" % [sale.place.display_name, price, line.each_morning, later]
		)
	return out


## The things that can be enchanted, in the order of their files
static func goods() -> Array[GoodsDefinition]:
	var out: Array[GoodsDefinition] = []
	for file in ResourceLoader.list_directory(GOODS):
		if file.ends_with(".tres"):
			var found: GoodsDefinition = load(GOODS.path_join(file))
			if found.essence != null:
				out.append(found)
	return out


static func goods_of(essence_id: StringName) -> Array[GoodsDefinition]:
	return goods().filter(func(g: GoodsDefinition) -> bool: return g.essence.id == essence_id)


## The orders of the practice screen, read without opening it
static func practice_orders() -> Array[EnchantingWish]:
	var out: Array[EnchantingWish] = []
	if not ResourceLoader.exists(PRACTICE):
		return out
	var state := (load(PRACTICE) as PackedScene).get_state()
	for i in state.get_node_property_count(0):
		if state.get_node_property_name(0, i) == &"orders":
			out.assign(state.get_node_property_value(0, i))
	return out


## Everything in the game that would break if this file went away. What a stall pays doesn't count,
## because the workshop takes that out by itself.
static func files_needing(path: String, town: TownDefinition) -> Array[String]:
	var out: Array[String] = []
	_search("res://", path, out)
	if town != null and town.resource_path in out:
		var taught := lessons(town, load(path) as EnchantmentShape)
		if taught.is_empty():
			out.erase(town.resource_path)
	out.erase(path)
	return out


static func _search(folder: String, text: String, out: Array[String]) -> void:
	if folder.trim_suffix("/") in SKIPPED_FOLDERS:
		return
	for file in DirAccess.get_files_at(folder):
		if file.get_extension() in SEARCHED_ENDINGS:
			var path := folder.path_join(file)
			if FileAccess.get_file_as_string(path).contains(text):
				out.append(path)
	for sub in DirAccess.get_directories_at(folder):
		if not sub.begins_with("."):
			_search(folder.path_join(sub), text, out)


static func _sales(town: TownDefinition) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if town != null:
		for place in town.places:
			for line in place.stock:
				out.append({place = place, line = line})
	return out


static func _add_wish(
	out: Array[TownWish], person: PersonDefinition, where: String, wanted: WantedGoods
) -> void:
	if wanted == null or wanted.wish == null or wanted.wish.wanted.is_empty():
		return
	var found := TownWish.new()
	found.who = person.display_name if person != null else "Somebody"
	found.where = where
	found.wish = wanted.wish
	if wanted.wish.essence != null:
		found.essence_ids = [wanted.wish.essence.id]
	else:
		for thing in goods():
			if wanted.is_right_kind(thing) and thing.essence.id not in found.essence_ids:
				found.essence_ids.append(thing.essence.id)
	out.append(found)
