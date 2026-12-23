class_name DodgeSense
extends RefCounted
## How the bots (and the scenarios) read a boss's floor: given what hurts where and when, the way to walk that
## isn't hit, or is hit last. Pure logic; BossSignature and Boss bring their own `hits` rule.

## The steps they try to get out.
const STEPS: Array[float] = [16.0, 32.0, 52.0, 76.0, 104.0]


## {} when standing still is fine for now, else {"move": direction, "urgent": bool}. `hits.call(point, seconds from
## now)` says whether that spot hurts then; `open.call(point)` whether one can walk straight there.
static func way_out(from: Vector2, speed: float, look_ahead: float, hits: Callable, open: Callable) -> Dictionary:
	var first := first_hit(from, Vector2.ZERO, 0.0, speed, look_ahead, hits)
	if first < 0.0:
		return {}
	var best := Vector2.ZERO
	var best_score := first
	for d in STEPS:
		for i in 16:
			var dir := Vector2.from_angle(TAU * i / 16.0)
			if not open.call(from + dir * d):
				continue
			var hit := first_hit(from, dir, d, speed, look_ahead, hits)
			if hit < 0.0:
				return {"move": dir, "urgent": false}
			if hit > best_score:
				best_score = hit
				best = dir
	return {"move": best, "urgent": first < 0.2}


## Seconds until a walk of `dist` along `dir` (then standing there) is hit; -1 = not within the look-ahead.
static func first_hit(from: Vector2, dir: Vector2, dist: float, speed: float, look_ahead: float, hits: Callable) -> float:
	var span := look_ahead + dist / speed
	var s := 0.05
	while s < span:
		if hits.call(from + dir * minf(dist, speed * s), s):
			return s
		s += 0.07
	return -1.0
