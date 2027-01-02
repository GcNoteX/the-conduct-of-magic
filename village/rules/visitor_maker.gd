class_name VisitorMaker
extends RefCounted

## Makes up the day's visitors from the village's plan: who they are, what they look like and what
## they want. The same village, day and luck always give the same people.

const COLOURS := 2

var village: VillageDefinition
var _dice := RandomNumberGenerator.new()
var _looks: Array[VisitorLook] = []
var _names: Array[String] = []
var _wants: Array[String] = []


func _init(new_village: VillageDefinition) -> void:
	village = new_village


func make_day(day: int, luck: int, known: Array[EnchantmentShape]) -> Array[ShopOrder]:
	_dice.seed = hash([day, luck])
	_looks.clear()
	_names.clear()
	_wants.clear()
	var plan := village.plan_for(day)
	var kinds := plan.kinds.duplicate()
	if plan.is_shuffled:
		for i in range(kinds.size() - 1, 0, -1):
			var j := _dice.randi_range(0, i)
			var moved: OrderKind = kinds[i]
			kinds[i] = kinds[j]
			kinds[j] = moved
	var out: Array[ShopOrder] = []
	for kind: OrderKind in kinds:
		out.append(_make(kind, known))
	return out


func _make(kind: OrderKind, known: Array[EnchantmentShape]) -> ShopOrder:
	var out := ShopOrder.new()
	out.group = kind.group
	out.brings_item = kind.brings_item
	out.look = _new_look(kind.looks_like_garrison)
	out.person_name = _new_name()
	_pick_wish(out, kind, known)
	out.price = out.goods.worth + village.fees.get(out.shape, 0)
	if not kind.brings_item:
		out.price += _price_in_shops(out.goods)
	var words := kind.words[_dice.randi_range(0, kind.words.size() - 1)]
	out.words = words.format({"item": out.goods.counted(1), "enchantment": out.shape.display_name})
	return out


## An item and an enchantment that go together, and not the same pair twice in a day if there is
## anything else to ask for
func _pick_wish(order: ShopOrder, kind: OrderKind, known: Array[EnchantmentShape]) -> void:
	var shapes := (
		village.weapon_enchantments if kind.is_weapon_enchantment else village.other_enchantments
	)
	var goods := village.items.filter(
		func(g: GoodsDefinition) -> bool:
			return g.is_weapon == kind.is_weapon and (kind.brings_item or _price_in_shops(g) > 0)
	)
	var all: Array[Array] = []
	for item: GoodsDefinition in goods:
		for shape in shapes:
			if shape in known and village.can_go_on(shape, item):
				all.append([item, shape])
	var fresh := all.filter(func(w: Array) -> bool: return w[0].id not in _wants)
	var from: Array = fresh if not fresh.is_empty() else all
	var wish: Array = from[_dice.randi_range(0, from.size() - 1)]
	order.goods = wish[0]
	order.shape = wish[1]
	_wants.append(String(order.goods.id))


## What it costs in the village, or 0 if nobody there sells it
func _price_in_shops(goods: GoodsDefinition) -> int:
	for place in village.places:
		for line in place.stock:
			if line.goods == goods:
				return line.price
	return 0


func _new_look(is_garrison: bool) -> VisitorLook:
	var bodies := village.garrison_bodies if is_garrison else village.villager_bodies
	var heads := village.garrison_heads if is_garrison else village.villager_heads
	var body := _unused(bodies, _looks.map(func(l: VisitorLook) -> PersonPart: return l.body))
	var head := _unused(heads, _looks.map(func(l: VisitorLook) -> PersonPart: return l.head))
	var out := VisitorLook.new()
	out.body = body
	out.head = head
	out.skin = head.skins[_dice.randi_range(0, head.skins.size() - 1)]
	out.clothes = _dice.randi_range(0, COLOURS - 1)
	out.hair = _dice.randi_range(0, COLOURS - 1)
	_looks.append(out)
	return out


## One that nobody else has today, as long as there are enough
func _unused(parts: Array[PersonPart], used: Array) -> PersonPart:
	var fresh := parts.filter(func(p: PersonPart) -> bool: return p not in used)
	var from: Array = fresh if not fresh.is_empty() else parts
	return from[_dice.randi_range(0, from.size() - 1)]


func _new_name() -> String:
	var fresh := Array(village.names).filter(func(n: String) -> bool: return n not in _names)
	var out: String = fresh[_dice.randi_range(0, fresh.size() - 1)]
	_names.append(out)
	return out
