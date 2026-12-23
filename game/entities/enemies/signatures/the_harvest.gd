extends BossSignature
## The Threshing Engine: it brings the harvest in. The ground round it is marked off in swaths, and two flail
## reels go round them from the outside in, on opposite sides. Cut ground stays cut: let a reel go by, then
## step out over the stubble behind it. From half health it goes round again, from the middle out.

const LEAD := 1.1
## Between one swath and the next.
const GAP := 0.55
## Reel speed along the swath, in cells a second.
const SPEED := 12.0
## Half a swath, in cells, and how far each side of its bats a reel reaches along it.
const HALF := 0.95
const REEL := 1.0
const REELS := 2

var _center := Vector2.ZERO
## Each lap: {h: the swath's half-size in cells, at: when its reels start, time: how long they take}.
var _laps: Array[Dictionary] = []
var _way := 1.0
var _first := 0.0
var _reels: Array[BossPiece] = []
var _lap := -1


func _begin() -> void:
	look_ahead = 1.6
	_center = to_grid(boss.global_position)
	_way = 1.0 if rng.randf() < 0.5 else -1.0
	_first = rng.randf()
	var sizes: Array[float] = [5.4, 3.5, 1.6]
	if tier == 2:
		sizes = [7.3, 5.4, 3.5, 1.6, 3.5, 5.4]
	var at := LEAD
	for h in sizes:
		var time := 8.0 * h / REELS / SPEED
		_laps.append({"h": h, "at": at, "time": time})
		at += time + GAP
	duration = at - GAP + 0.1


## Where along the swath's square a point is, 0..1 (cells, from the centre).
static func _along(g: Vector2, h: float) -> float:
	var x := clampf(g.x / h, -1.0, 1.0)
	var y := clampf(g.y / h, -1.0, 1.0)
	if absf(g.x) >= absf(g.y):
		return (1.0 + y) / 8.0 if g.x > 0.0 else (5.0 - y) / 8.0
	return (3.0 - x) / 8.0 if g.y > 0.0 else (7.0 + x) / 8.0


static func _point(u: float, h: float) -> Vector2:
	var s := fposmod(u, 1.0) * 8.0
	if s < 2.0:
		return Vector2(h, (s - 1.0) * h)
	if s < 4.0:
		return Vector2((3.0 - s) * h, h)
	if s < 6.0:
		return Vector2(-h, (5.0 - s) * h)
	return Vector2((s - 7.0) * h, -h)


func _reel_at(lap: Dictionary, reel: int, time: float) -> float:
	var k := (time - float(lap.at)) / float(lap.time)
	return _first + (float(reel) + k) / REELS * _way


func hits_at(p: Vector2, time: float) -> bool:
	var g := to_grid(p) - _center
	var out := maxf(absf(g.x), absf(g.y))
	for lap in _laps:
		if time < float(lap.at) or time > float(lap.at) + float(lap.time):
			continue
		var h: float = lap.h
		if absf(out - h) > HALF:
			continue
		var u := _along(g, h)
		for reel in REELS:
			var off := fposmod(u - _reel_at(lap, reel, time) + 0.5, 1.0) - 0.5
			if absf(off) * 8.0 * h < REEL:
				return true
	return false


func push_from(p: Vector2) -> Vector2:
	var best := boss.global_position
	for r in _reels:
		if r.visible and r.position.distance_to(p) < best.distance_to(p):
			best = r.position
	return best


func _step(_delta: float) -> void:
	if _reels.is_empty():
		for i in REELS:
			_reels.append(piece(&"reel_a", boss.global_position, 11.0))
			_reels[i].visible = false
	var live := -1
	for i in _laps.size():
		if t >= float(_laps[i].at) and t <= float(_laps[i].at) + float(_laps[i].time):
			live = i
	if live >= 0 and live != _lap:
		_lap = live
		thump(boss.global_position, &"sig_reap", 1.5)
	for i in REELS:
		if live < 0:
			_reels[i].visible = false
			continue
		var at := from_grid(_center + _point(_reel_at(_laps[live], i, t), _laps[live].h))
		_reels[i].position = at
		_reels[i].visible = is_floor(at)
		_reels[i].look = &"reel_a" if int(t * 16.0) % 2 == 0 else &"reel_b"


func _band(from: float, to: float) -> Array[PackedVector2Array]:
	# The square ring between two half-sizes, as four strips.
	var out: Array[PackedVector2Array] = []
	for strip: Rect2 in [Rect2(-to, -to, to * 2.0, to - from), Rect2(-to, from, to * 2.0, to - from),
			Rect2(-to, -from, to - from, from * 2.0), Rect2(from, -from, to - from, from * 2.0)]:
		var a := _center + strip.position
		var b := _center + strip.end
		out.append(PackedVector2Array([from_grid(a), from_grid(Vector2(b.x, a.y)), from_grid(b), from_grid(Vector2(a.x, b.y))]))
	return out


func _paint(ci: Node2D) -> void:
	# Stubble where the last lap went, the next swath in red, reels' way shown by the chevrons ahead of them.
	for i in _laps.size():
		var lap := _laps[i]
		var h: float = lap.h
		var over := t > float(lap.at) + float(lap.time)
		var later := false
		for j in range(i + 1, _laps.size()):
			later = later or (is_equal_approx(float(_laps[j].h), h) and t > float(_laps[j].at) - GAP - 0.2)
		if over and not later:
			for poly in _band(h - HALF, h + HALF):
				fill(ci, poly, Color(0.85, 0.7, 0.34, 0.2))
			continue
		var k := warn(float(lap.at), LEAD if i == 0 else GAP + 0.6)
		if k <= 0.0 or over:
			continue
		for poly in _band(h - HALF, h + HALF):
			fill(ci, poly, Color(WARN, 0.1 + 0.2 * k))
		var time := maxf(t, float(lap.at))
		for reel in REELS:
			for n in 4:
				var u := _reel_at(lap, reel, time) + _way * (n * 0.9 + 0.8) / (8.0 * h)
				var at := from_grid(_center + _point(u, h))
				var next := from_grid(_center + _point(u + _way * 0.02, h))
				var dir := (next - at).normalized()
				var side := dir.orthogonal() * 7.0
				if is_floor(at):
					ci.draw_polyline(PackedVector2Array([at - side - dir * 5.0, at + dir * 4.0, at + side - dir * 5.0]),
						Color(1.0, 0.85, 0.5, k * (0.9 - n * 0.2)), 2.0)
