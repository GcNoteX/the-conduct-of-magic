class_name Footsteps
extends Node

## The player's footsteps on the map. Steps follow the distance walked, so they keep time with
## the movement at any speed, and sound like the ground under the player.

## Map units in one step on a road. On slow ground steps are shorter, so they slow down too,
## but less than the player does.
const STRIDE := 58.0
## However fast the player goes, nobody steps quicker than this
const MOST_EACH_SECOND := 3.5
## Moving further than this in one frame isn't walking, such as when a saved run is opened
const LONGEST_MOVE := 60.0
## The first step comes soon after setting off
const HEAD_START := 0.6

var _session: TownSession
var _last := Vector2.ZERO
## How far along the next step is, from 0 to 1
var _part := HEAD_START


func show_session(session: TownSession) -> void:
	_session = session
	_last = session.run.position
	_part = HEAD_START


func _process(delta: float) -> void:
	if _session == null:
		return
	var at := _session.run.position
	var moved := at.distance_to(_last)
	_last = at
	if not _session.travel.is_walking():
		_part = HEAD_START
		return
	if moved <= 0.0 or moved > LONGEST_MOVE:
		return
	var terrain := _session.town.terrain
	var slowness := maxf(terrain.slowness_at(at, _session.run.finished), 1.0)
	_part += minf(moved / STRIDE * sqrt(slowness), delta * MOST_EACH_SECOND)
	if _part >= 1.0:
		_part = fmod(_part, 1.0)
		SoundPlayer.play(terrain.footsteps_at(at, _session.run.finished))
