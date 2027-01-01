class_name TownRequest
extends Resource

## One request on the map, from when somebody starts asking until it's done or missed

enum State { ASKING, TAKEN, DONE, MISSED }

@export var definition: RequestDefinition
@export var state: State = State.ASKING
## The time it was agreed to, in minutes since the start
@export var taken_at: float = 0.0
## When it was done or missed
@export var ended_at: float = 0.0


func is_open() -> bool:
	return state == State.ASKING or state == State.TAKEN


func has_deadline() -> bool:
	return state == State.TAKEN and definition.hours > 0


func deadline() -> float:
	return taken_at + definition.hours * TownClock.HOUR


## How much of the time is left, from 1 down to 0
func time_left(now: float) -> float:
	return clampf((deadline() - now) / (definition.hours * TownClock.HOUR), 0.0, 1.0)
