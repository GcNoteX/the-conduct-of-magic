class_name TownClock
extends RefCounted

## Turns minutes since midnight of day 1 into days and times of day

const HOUR := 60.0
const DAY := 1440.0
## When the next day's requests and stock arrive
const MORNING := 360.0
const START := 480.0
## New people come asking this often, from the morning until LAST_ARRIVALS
const ARRIVALS_EVERY := 240.0
const LAST_ARRIVALS := 1080.0
## The clock people see moves this many minutes at a time
const TICK := 10.0
## Lengths of time are rounded to this many minutes
const SPAN_STEP := 5.0


## Days are counted from morning to morning, so 2:00 still belongs to the day before
static func day_of(now: float) -> int:
	return floori((now - MORNING) / DAY) + 1


static func next_morning(now: float) -> float:
	return day_of(now) * DAY + MORNING


## When new people come asking next. Nobody new comes at night.
static func next_arrivals(now: float) -> float:
	var next := (floorf((now - MORNING) / ARRIVALS_EVERY) + 1.0) * ARRIVALS_EVERY + MORNING
	var time := fposmod(next, DAY)
	var is_day := time >= MORNING and time <= LAST_ARRIVALS
	return next if is_day else next_morning(now)


## The time of day, rounded down to the last tick
static func clock_text(now: float, tick: float = TICK) -> String:
	var minute := floori(floorf(fposmod(now, DAY) / tick) * tick)
	return "%d:%02d" % [floori(minute / HOUR), minute % 60]


static func span_text(minutes: float) -> String:
	var whole := maxi(roundi(minutes / SPAN_STEP), 1) * int(SPAN_STEP)
	if whole < 60:
		return "%d min" % whole
	if whole % 60 == 0:
		return "%d h" % (whole / 60)
	return "%d h %02d min" % [whole / 60, whole % 60]


## How dark it is outside, from 0 in the day to 1 at night
static func darkness(now: float) -> float:
	var hour := fposmod(now, DAY) / HOUR
	return maxf(smoothstep(18.5, 21.5, hour), 1.0 - smoothstep(5.0, 7.0, hour))
