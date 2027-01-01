class_name HudView
extends Control

## One layout of the heads-up display: where the time, gold, energy, bag and quests are. TownHud
## switches between them. They all show the same HudLedger, and none of them has any rules.

## Something slid in or out, so the map and the panels get more or less room
signal moved

## What can be opened
enum Part { NONE, BAG, QUESTS }

const SLIDE_SECONDS := 0.25
## How much of a larger text size drawers get wider by
const WIDENING := 0.5

var ledger: HudLedger
## What is open now
var part := Part.NONE

var _sliding: Tween


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Takes a run, without counting up to its numbers
func show_session() -> void:
	refresh()


## Shows everything as it is now
func refresh() -> void:
	pass


## For while time runs: only what the clock changes, `tick` minutes at a time
func pass_time(_tick: float) -> void:
	pass


## Opens the bag or the quests, or closes them
func open(new_part: Part) -> void:
	part = new_part


## Opens the quests and the bag together where a layout can, and otherwise the one seen last
func toggle(last_part: Part) -> void:
	open(Part.NONE if part != Part.NONE else maxi(last_part, Part.BAG) as Part)


## What the arrow keys move around in while something is open
func open_drawer() -> Control:
	return null


## The room the map leaves free: left, top, right and bottom
func map_margins() -> Vector4:
	return Vector4.ZERO


## The room that panels leave free: left, top, right and bottom
func panel_margins() -> Vector4:
	return map_margins()


## How much of the left and right the map of the whole town should keep clear of, if it can
func whole_map_covers() -> Vector2:
	return Vector2.ZERO


## How much of the top right corner of the map something lies over that isn't in the margins
func corner_size() -> Vector2:
	return Vector2.ZERO


## How high the things along the bottom of the map are
func bottom_height() -> float:
	return 0.0


## A width that grows with the size of the text, though not as fast
func _wide(width: float) -> float:
	return roundf(width * lerpf(1.0, maxf(Settings.get_text_scale(), 1.0), WIDENING))


## Slides a property of this view from 0 to 1, or back
func _slide(property: NodePath, is_open: bool) -> void:
	if _sliding != null:
		_sliding.kill()
	var goal := 1.0 if is_open else 0.0
	if not Settings.interface.eases_panels or not is_visible_in_tree():
		set_indexed(property, goal)
		return
	_sliding = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_sliding.tween_property(self, property, goal, SLIDE_SECONDS)
