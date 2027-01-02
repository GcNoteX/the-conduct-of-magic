@tool
class_name WeaponRule
extends OrderRule

## Only the garrison may have weapons enchanted, or have enchantments for weapons put on anything

@export var weapon_enchantments: Array[EnchantmentShape] = []


func is_broken_by(order: ShopOrder) -> bool:
	if order.group == OrderKind.Group.GARRISON:
		return false
	return order.goods.is_weapon or order.shape in weapon_enchantments


## Who they are, or the rule about them, next to the weapon or the enchantment for weapons
func is_shown_broken_by(order: ShopOrder, one: Fact, other: Fact) -> bool:
	if not is_broken_by(order):
		return false
	var both := [one, other]
	var shows_who := Fact.GROUP in both or Fact.RULE in both
	var shows_weapon := Fact.ITEM in both and order.goods.is_weapon
	var shows_enchantment := Fact.ENCHANTMENT in both and order.shape in weapon_enchantments
	return shows_who and (shows_weapon or shows_enchantment)
