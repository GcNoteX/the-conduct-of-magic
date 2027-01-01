class_name BoardSpot
extends RefCounted

## What is at one point of a binding: a node, a plain thread, a finished enchantment or nothing

enum Kind { NOTHING, NODE, THREAD, ENCHANTMENT }

var kind := Kind.NOTHING
var cell := Vector2i.ZERO
var thread := Vector4i.ZERO
var enchantment: PlacedEnchantment


static func of_node(new_cell: Vector2i) -> BoardSpot:
	var out := BoardSpot.new()
	out.kind = Kind.NODE
	out.cell = new_cell
	return out


static func of_thread(new_thread: Vector4i) -> BoardSpot:
	var out := BoardSpot.new()
	out.kind = Kind.THREAD
	out.thread = new_thread
	return out


static func of_enchantment(new_enchantment: PlacedEnchantment) -> BoardSpot:
	var out := BoardSpot.new()
	out.kind = Kind.ENCHANTMENT
	out.enchantment = new_enchantment
	return out


func same_as(other: BoardSpot) -> bool:
	return (
		kind == other.kind
		and cell == other.cell
		and thread == other.thread
		and enchantment == other.enchantment
	)
