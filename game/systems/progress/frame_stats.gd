class_name FrameStats
extends RefCounted
## Adds up how long the frames of one floor took. Frames are grouped into windows of WINDOW frames (one second of
## game time in a `--fixed-fps 60` run), so the same seed cuts the same windows on every machine and a slow one can be
## found again. Pure logic: FrameLog feeds it, FrameReport reads the row.

const WINDOW := 60
## Milliseconds a frame may take at 60 a second.
const BUDGET := 1000.0 / 60.0
## Histogram step and size for the percentiles; the last bucket takes everything slower.
const STEP := 0.1
const BUCKETS := 2000

var frames := 0
var total := 0.0
var over := 0
var slowest := 0.0
var bot_total := 0.0
var fight_frames := 0
var fight_total := 0.0
## When the slowest frame came (frame number).
var slowest_at := 0
## The slowest window, its single slowest frame left out (one freeze isn't a slow second; `slowest` has it): {"ms", "at" (seconds of game time in) and whatever the caller said was going on}.
var worst := {}
var _buckets := PackedInt32Array()
var _window_frames := 0
var _window_total := 0.0
var _window_slowest := 0.0


func _init() -> void:
	_buckets.resize(BUCKETS)


## One frame's milliseconds, without the `bot_ms` its bots spent thinking. Returns true when it filled a window: call end_window next.
func add(ms: float, bot_ms: float = 0.0) -> bool:
	frames += 1
	bot_total += bot_ms
	total += ms
	over += 1 if ms > BUDGET else 0
	if ms > slowest:
		slowest = ms
		slowest_at = frames
	_buckets[clampi(int(ms / STEP), 0, BUCKETS - 1)] += 1
	_window_frames += 1
	_window_total += ms
	_window_slowest = maxf(_window_slowest, ms)
	return _window_frames >= WINDOW


## Closes the window: whether there was a fight on, when it was, and what to say about it if it is the slowest so far
## (`describe` is only called then).
func end_window(fighting: bool, at: float, describe: Callable) -> void:
	if fighting:
		fight_frames += _window_frames
		fight_total += _window_total
	var ms := (_window_total - _window_slowest) / maxi(1, _window_frames - 1)
	if ms > float(worst.get("ms", 0.0)):
		worst = {"ms": snappedf(ms, 0.01), "at": snappedf(at, 0.1)}
		worst.merge(describe.call() as Dictionary)
	_window_frames = 0
	_window_total = 0.0
	_window_slowest = 0.0


## The time that `share` of the frames stayed under.
func percentile(share: float) -> float:
	var left := ceili(frames * share)
	for i in BUCKETS:
		left -= _buckets[i]
		if left <= 0:
			return minf((i + 1) * STEP, slowest)
	return slowest


## Milliseconds this machine needs for a fixed bit of work, so the report's limits can follow a slow or busy one.
static func yardstick() -> float:
	var best := INF
	for turn in 5:
		var began := Time.get_ticks_usec()
		var spot := Vector2.ONE
		for i in 20000:
			spot = (spot + Vector2(i, 1.0)).normalized()
		best = minf(best, (Time.get_ticks_usec() - began) / 1000.0)
	return best


func row() -> Dictionary:
	return {"frames": frames, "ms": snappedf(total / maxi(1, frames), 0.01), "p99": snappedf(percentile(0.99), 0.01), "slowest": snappedf(slowest, 0.1), "slowest_at": snappedf(float(slowest_at) / WINDOW, 0.1),
		"over": over, "bot_ms": snappedf(bot_total / maxi(1, frames), 0.01), "fight_frames": fight_frames, "fight_ms": snappedf(fight_total / maxi(1, fight_frames), 0.01), "worst": worst}
