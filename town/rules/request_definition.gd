class_name RequestDefinition
extends Resource

## Something a person wants: goods, sometimes enchanted, brought to where they are

@export var id: StringName = &""
@export var person: PersonDefinition
@export var position: Vector2 = Vector2.ZERO
## What they say when asked what they need
@export_multiline var words: String = ""
@export_multiline var thanks: String = ""
@export var goods: GoodsDefinition
@export var count: int = 1
## What has to be done to the item, or null for plain goods
@export var wish: EnchantingWish
@export var pay: int = 20
## Hours from when they start asking until it's too late, or 0 for no rush
@export var hours: int = 0
## The first day somebody may ask for this
@export var first_day: int = 1
## Something that is done for good once this is handed over, such as mending the bridge. Such a
## request is asked only once.
@export var finishes: StringName = &""


## Whether something in the bag is what they asked for, ignoring how many
func is_met_by(carried: CarriedGoods) -> bool:
	if carried.goods != goods:
		return false
	if wish == null:
		return carried.design == null
	return wish.problem_with(carried.design).is_empty()


func is_limited() -> bool:
	return hours > 0


func describe() -> String:
	var out := goods.counted(count)
	if wish != null:
		out += " with " + wish.describe()
	return out[0].to_upper() + out.substr(1)
