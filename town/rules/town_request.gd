class_name TownRequest
extends Resource

## One request on the map, from when somebody starts asking until it's done or missed

enum State { ASKING, TAKEN, DONE, MISSED }

@export var definition: RequestDefinition
@export var state: State = State.ASKING
## When they started asking, in minutes since the start. Saves from before this was kept have -1.
@export var asked_at: float = -1.0
## When it was done or missed
@export var ended_at: float = 0.0


func is_open() -> bool:
	return state == State.ASKING or state == State.TAKEN


func has_deadline() -> bool:
	return is_open() and definition.is_limited()


func deadline() -> float:
	return asked_at + definition.hours * TownClock.HOUR


## How much of the time is left, from 1 down to 0
func time_left(now: float) -> float:
	return clampf((deadline() - now) / (definition.hours * TownClock.HOUR), 0.0, 1.0)
