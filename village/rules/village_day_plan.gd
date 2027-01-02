@tool
class_name VillageDayPlan
extends Resource

## Who comes to the shop on one day, in order. Each is picked from a short list of sorts.

@export var kinds: Array[OrderKind] = []
## Whether they come in any order, so the day can't be learned by heart
@export var is_shuffled: bool = false
