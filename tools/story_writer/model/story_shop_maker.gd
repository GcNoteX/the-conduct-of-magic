@tool
class_name StoryShopMaker
extends RefCounted

## Adds, copies and deletes places, stalls and goods, and puts things up for sale or for learning.
## Each is one thing to undo. What is in use can't be deleted; StoryInUse says why.

## What a house costs until the writer says something else
const HOUSE_PRICE := 1000
const COPY_BESIDE := Vector2(60, 0)

var maker: StoryMaker
var document: StoryDocument


func _init(new_maker: StoryMaker) -> void:
	maker = new_maker
	document = maker.document


func add_place(display_name: String, at: Vector2) -> PlaceDefinition:
	var out := PlaceDefinition.new()
	out.display_name = display_name
	_add_place(out, at, "New place")
	return out


## The same goods, prices and lessons under another name
func copy_place(place: PlaceDefinition) -> PlaceDefinition:
	var out := StoryMaker.copy_of(place) as PlaceDefinition
	out.display_name = "%s (copy)" % place.display_name
	_add_place(out, place.position + COPY_BESIDE, "Copy place")
	return out


## A stall nobody comes to yet. It looks like the first one until the writer picks a picture.
func add_stall(display_name: String, at: Vector2) -> StallSpot:
	var out := StallSpot.new()
	out.display_name = display_name
	var stalls := document.world.town.stalls
	if not stalls.is_empty():
		out.backdrop = stalls[0].backdrop
	_add_stall(out, at, "New stall")
	return out


## The same people come to both
func copy_stall(stall: StallSpot) -> StallSpot:
	var out := StoryMaker.copy_of(stall) as StallSpot
	out.display_name = "%s (copy)" % stall.display_name
	_add_stall(out, stall.position + COPY_BESIDE, "Copy stall")
	return out


## New goods are always made from others, so that nothing about them is left empty
func copy_goods(goods: GoodsDefinition, display_name: String) -> GoodsDefinition:
	var out := StoryMaker.copy_of(goods) as GoodsDefinition
	out.display_name = display_name
	maker.name_file(out, StoryFiles.GOODS, display_name, "goods")
	var at := document.world.goods.find(goods) + 1
	document.insert(document.world, &"goods", out, at, "New goods")
	return out


## Deletes a place, a stall or goods, unless it's in use. Returns why it wasn't, or "" if it was.
func delete(thing: Resource) -> String:
	var reason := StoryInUse.reason(document.world, thing)
	if not reason.is_empty():
		return reason
	if thing is PlaceDefinition:
		document.remove(document.world.town, &"places", thing, "Delete place")
	elif thing is StallSpot:
		document.remove(document.world.town, &"stalls", thing, "Delete stall")
	elif thing is GoodsDefinition:
		document.remove(document.world, &"goods", thing, "Delete goods")
	return ""


## Puts something up for sale, for what it costs elsewhere if somebody else has it
func sell(place: PlaceDefinition, goods: GoodsDefinition) -> StockLine:
	var out := StockLine.new()
	out.goods = goods
	var elsewhere := _line_elsewhere(goods)
	if elsewhere != null:
		out.price = elsewhere.price
		out.each_morning = elsewhere.each_morning
	elif goods.worth > 0:
		out.price = goods.worth
	document.insert(place, &"stock", out, -1, "Something to sell")
	return out


func teach(place: PlaceDefinition, shape: EnchantmentShape) -> LessonDefinition:
	var out := LessonDefinition.new()
	out.shape = shape
	document.insert(place, &"lessons", out, -1, "Something to teach")
	return out


## Starts or stops selling the house at a place. What is said about it stays for another time.
func set_house_for_sale(place: PlaceDefinition, is_for_sale: bool) -> void:
	var price := HOUSE_PRICE if is_for_sale else 0
	document.set_value(place, &"house_price", price, "House for sale")


func _add_place(place: PlaceDefinition, at: Vector2, name: String) -> void:
	place.id = maker.free_id(place.display_name, "place")
	place.position = at.round()
	document.insert(document.world.town, &"places", place, -1, name)


func _add_stall(stall: StallSpot, at: Vector2, name: String) -> void:
	maker.name_file(stall, StoryFiles.STALLS, stall.display_name, "stall")
	stall.position = at.round()
	document.insert(document.world.town, &"stalls", stall, -1, name)


## How another place sells something for gold, or null if none does
func _line_elsewhere(goods: GoodsDefinition) -> StockLine:
	for place in document.world.town.places:
		for line in place.stock:
			if line.goods == goods and line.price > 0:
				return line
	return null
