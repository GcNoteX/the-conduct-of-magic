@tool
class_name EnchantmentLook
extends RefCounted

## A line style for finished enchantments: what runs along the threads, what closes loose ends,
## the ornament around each node, and what sits in the middle. Parts can be used on their own.

enum Part { THREADS, ENDS, NODES, MIDDLE }

var display_name: String = ""
var link_art: StrokeArt
var end_art: StrokeArt
var frame_art: Dictionary[NodeType, StrokeArt] = {}
## Null for an empty middle
var heart_art: StrokeArt
var ends_on_corners := false


static func of_shape(shape: EnchantmentShape) -> EnchantmentLook:
	var out := EnchantmentLook.new()
	out.display_name = shape.display_name
	out.link_art = shape.link_art
	out.end_art = shape.end_art
	out.frame_art = shape.frame_art
	out.heart_art = shape.heart_art
	out.ends_on_corners = shape.ends_on_corners
	return out


## Gives an enchantment some parts of this style, or all of them
func dress(shape: EnchantmentShape, parts: Array[Part]) -> void:
	if Part.THREADS in parts:
		shape.link_art = link_art.duplicate(true)
	if Part.ENDS in parts:
		shape.end_art = end_art.duplicate(true)
		shape.ends_on_corners = ends_on_corners
	if Part.NODES in parts:
		shape.frame_art = _copy_frames()
	if Part.MIDDLE in parts:
		shape.heart_art = null if heart_art == null else heart_art.duplicate(true)


## Whether an enchantment already has this part of the style
func is_worn_by(shape: EnchantmentShape, part: Part) -> bool:
	match part:
		Part.THREADS:
			return _same(shape.link_art, link_art)
		Part.ENDS:
			return _same(shape.end_art, end_art) and shape.ends_on_corners == ends_on_corners
		Part.NODES:
			return (
				ContentSignature.of_value(shape.frame_art) == ContentSignature.of_value(frame_art)
			)
	return _same(shape.heart_art, heart_art)


## The same for two styles of which these parts look alike
func signature(parts: Array[Part]) -> String:
	var out: PackedStringArray = []
	if Part.THREADS in parts:
		out.append(ContentSignature.of(link_art))
	if Part.ENDS in parts:
		out.append("%s %s" % [ContentSignature.of(end_art), ends_on_corners])
	if Part.NODES in parts:
		out.append(ContentSignature.of_value(frame_art))
	if Part.MIDDLE in parts:
		out.append(ContentSignature.of(heart_art))
	return " ".join(out)


func _copy_frames() -> Dictionary[NodeType, StrokeArt]:
	var out: Dictionary[NodeType, StrokeArt] = {}
	for type in frame_art:
		out[type] = frame_art[type].duplicate(true)
	return out


static func _same(a: StrokeArt, b: StrokeArt) -> bool:
	return ContentSignature.of(a) == ContentSignature.of(b)
