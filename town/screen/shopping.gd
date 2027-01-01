class_name Shopping
extends RefCounted

## Buying several of a thing with one press. Each one goes through TownSession.buy, so the same
## rules hold: it stops when the stock, the gold or the bag runs out.

## How many one press can buy. 0 means as many as possible.
const AS_MANY_AS_POSSIBLE := 0
const COUNTS: Array[int] = [1, 5, AS_MANY_AS_POSSIBLE]
const COUNT_NAMES: Dictionary[int, String] = {1: "1", 5: "5", AS_MANY_AS_POSSIBLE: "Most"}


## How many of something can really be bought now, up to `wanted`
static func possible(
	session: TownSession, place: PlaceDefinition, index: int, wanted: int
) -> int:
	var line := place.stock[index]
	var most := session.stock_left(place, index)
	if line.price > 0:
		most = mini(most, floori(session.run.gold / float(line.price)))
	if wanted != AS_MANY_AS_POSSIBLE:
		most = mini(most, wanted)
	while most > 0 and not session.run.bag.has_room_for(line.goods, most):
		most -= 1
	return most


## Buys up to `wanted` of something. Returns how many were bought.
static func buy(session: TownSession, place: PlaceDefinition, index: int, wanted: int) -> int:
	var count := possible(session, place, index, wanted)
	for i in count:
		session.buy(place, index)
	return count
