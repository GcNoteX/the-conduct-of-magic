@tool
class_name TownClock
extends RefCounted

## Turns minutes since midnight of day 1 into days and times of day

const HOUR := 60.0
const DAY := 1440.0
## When the next day's goods arrive
const MORNING := 360.0
const START := 480.0
## The clock people see moves this many minutes at a time
const TICK := 10.0
## Lengths of time are rounded to this many minutes
const SPAN_STEP := 5.0


## Days are counted from morning to morning, so 2:00 still belongs to the day before
static func day_of(now: float) -> int:
	return floori((now - MORNING) / DAY) + 1


static func next_morning(now: float) -> float:
	return day_of(now) * DAY + MORNING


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


## How wide the clock can get in a font, so it can be given that room from the start
static func widest_text(font: Font, font_size: int) -> float:
	var out := 0.0
	for hour in 24:
		for minute in range(0, 60, int(TICK)):
			var text := "%d:%02d" % [hour, minute]
			var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
			out = maxf(out, width)
	return ceilf(out)
