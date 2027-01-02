@tool
class_name VisitorLook
extends Resource

## What one visitor to the shop looks like: a body, a head and their colours

@export var body: PersonPart
@export var head: PersonPart
@export var skin: int = 0
@export var clothes: int = 0
@export var hair: int = 0


func is_same_person(other: VisitorLook) -> bool:
	return body == other.body and head == other.head and skin == other.skin
