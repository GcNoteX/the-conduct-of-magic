@tool
class_name WeaponRule
extends OrderRule

## Only the garrison may have weapons enchanted, or have enchantments for weapons put on anything

@export var weapon_enchantments: Array[EnchantmentShape] = []


func is_broken_by(order: ShopOrder) -> bool:
	if order.group == OrderKind.Group.GARRISON:
		return false
	return order.goods.is_weapon or order.shape in weapon_enchantments
