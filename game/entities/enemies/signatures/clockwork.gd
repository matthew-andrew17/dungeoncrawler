extends BossSignature
## The Ossuary Curator: overwound. Two clock hands swing round it, the long one faster than the short one;
## walk round with them. At half health the spring slips: they stop, strike, and run backwards, faster.

const LEAD := 1.2
const LONG := 190.0
const SHORT := 120.0
const HALF := 7.0
const HUB := 14.0
const FAST := 0.95
const SLOW := 0.5
const PAUSE := 0.8

var _center := Vector2.ZERO
var _a := 0.0
var _way := 1.0
var _forward := 3.6
var _back := 0.0
var _struck := false
## Which stretches have been heard ticking: forward, back.
var _heard := 0


func _begin() -> void:
	_center = boss.global_position
	_way = 1.0 if rng.randf() < 0.5 else -1.0
	_back = 3.2 if tier == 2 else 0.0
	# The long hand starts a quarter turn behind whoever it's after, so there's time to see which way it goes.
	_a = boss.facing.angle() - _way * 1.7
	duration = LEAD + _forward + (PAUSE + _back if _back > 0.0 else 0.0)


## Seconds of clockwork run off by `time`: forward, a stop, then back at 1.35x.
func _wound(time: float) -> float:
	var s := clampf(time - LEAD, 0.0, _forward)
	return s - clampf(time - LEAD - _forward - PAUSE, 0.0, _back) * 1.35


func _hands(time: float) -> Array[Vector2]:
	var w := _wound(time) * _way
	return [Vector2.from_angle(_a + w * FAST) * LONG, Vector2.from_angle(_a + PI + w * SLOW) * SHORT]


func _live(time: float) -> bool:
	return time >= LEAD and (time < LEAD + _forward or time >= LEAD + _forward + PAUSE)


func hits_at(p: Vector2, time: float) -> bool:
	if not _live(time) or p.distance_to(_center) < HUB:
		return false
	for h in _hands(time):
		if to_lane(p, _center, _center + h) < HALF:
			return true
	return false


## The hands sweep you along, they don't throw you out.
func push_from(p: Vector2) -> Vector2:
	var back := -1.0 if t > LEAD + _forward else 1.0
	return p - (p - _center).normalized().orthogonal() * _way * back * 10.0


func _step(_delta: float) -> void:
	if _heard == 0 and t >= LEAD:
		_heard = 1
		sound(&"sig_clockwork", _center)
	elif _heard == 1 and _back > 0.0 and t >= LEAD + _forward + PAUSE:
		_heard = 2
		sound(&"sig_clockwork", _center, 1.15)
	if not _struck and _back > 0.0 and t >= LEAD + _forward:
		_struck = true
		thump(_center, &"sig_strike", 4.0)


func _paint(ci: Node2D) -> void:
	var live := _live(t)
	var k := warn(LEAD, LEAD) if t < LEAD else 1.0
	for i in 12:
		var out := Vector2.from_angle(TAU * i / 12.0)
		var a := _center + out * 96.0
		if is_floor(a):
			ci.draw_line(a, a + out * (10.0 if i % 3 else 18.0), Color(0.85, 0.7, 0.35, 0.5 * k), 2.0)
	var turning := _way * (-1.0 if t > LEAD + _forward else 1.0)
	var hands := _hands(t)
	for i in 2:
		var tip := _center + hands[i]
		var a0 := hands[i].angle()
		# The sweep ahead of the hand: which way it's going.
		fill(ci, slice(_center, a0, a0 + turning * 0.5, hands[i].length()), Color(WARN, 0.1 + 0.08 * k))
		var brass := Color("c9a04a") if i == 0 else Color("9a7434")
		fill(ci, lane(_center, tip, HALF), Color(WARN, 0.35 if live else 0.15 + 0.15 * k))
		fill(ci, lane(_center, _center + hands[i] * 0.94, 3.5), brass.darkened(0.45))
		fill(ci, lane(_center + Vector2(0, -1), _center + hands[i] * 0.93 + Vector2(0, -1), 2.0), brass if live or fmod(t, 0.24) < 0.12 else brass.lightened(0.4))
		var dir := hands[i].normalized()
		var head := _center + hands[i] * 0.86
		fill(ci, PackedVector2Array([head + dir.orthogonal() * 8.0, _center + hands[i], head - dir.orthogonal() * 8.0, head - dir * 6.0]), brass)
	FastDraw.disc(ci, _center, HUB - 2.0, Color("6b5024"))
	FastDraw.ring(ci, _center, HUB - 2.0, Color("e2c06a"), 1.5)
