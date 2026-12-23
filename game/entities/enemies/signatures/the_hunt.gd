extends BossSignature
## Warden Ashby: loose the hounds. His dogs aren't there to stand and fight; each crosses the ride flat
## out along a marked run through where you stand. At half health they come from every side, and then the
## whole pack at once, side by side, with room between them for someone who holds their nerve.

const LEAD := 0.95
const EVERY := 0.62
const SPEED := 330.0
const HALF := 10.0
const PACK := 5
const PACK_GAP := 40.0
const PACK_WAIT := 0.9

## One run: from, to, when the hound sets off, the hound.
class Run:
	var a := Vector2.ZERO
	var b := Vector2.ZERO
	var at := 0.0
	var hound: ActorSprite
	var body: Node2D

var _runs: Array[Run] = []
var _singles := 2
var _next := 0
var _packed := false


func _begin() -> void:
	roots_boss = false
	_singles = 5 if tier == 2 else 2
	duration = 60.0


func _goal(i: int) -> Vector2:
	var players := PlayerRegistry.get_alive_players()
	return (players[i % players.size()] as Node2D).global_position if not players.is_empty() else boss.global_position


## The arena's edge in both directions through a point.
func _across(p: Vector2, dir: Vector2) -> PackedVector2Array:
	var parts := Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([p - dir * 700.0, p + dir * 700.0]), clip)
	return parts[0] if not parts.is_empty() else PackedVector2Array([p - dir * 100.0, p + dir * 100.0])


func _add_run(p: Vector2, dir: Vector2, at: float) -> void:
	var ends := _across(p, dir)
	var run := Run.new()
	run.a = ends[0]
	run.b = ends[1]
	run.at = at
	_runs.append(run)
	duration = maxf(_last_start() + PACK_WAIT + 3.0 if tier == 2 and not _packed else 0.0, at + run.a.distance_to(run.b) / SPEED + 0.2)


func _last_start() -> float:
	return LEAD + EVERY * (_singles - 1)


func hits_at(p: Vector2, time: float) -> bool:
	for run in _runs:
		if time >= run.at and to_lane(p, run.a, run.b) < HALF and p.distance_to(_hound_at(run, time)) < HALF + 3.0:
			return true
	return false


func _hound_at(run: Run, time: float) -> Vector2:
	return run.a.move_toward(run.b, maxf(time - run.at, 0.0) * SPEED)


func push_from(p: Vector2) -> Vector2:
	for run in _runs:
		if p.distance_to(_hound_at(run, t)) < HALF + 8.0:
			return p - (run.b - run.a).normalized() * 10.0
	return super(p)


func _step(delta: float) -> void:
	if _next < _singles and t >= EVERY * _next:
		# Steep and shallow runs in turn, so no two in a row can be dodged the same way.
		var a := (0.45 if _next % 2 else -0.45) + rng.randf_range(-0.25, 0.25) + (PI if rng.randf() < 0.5 else 0.0)
		_add_run(_goal(_next), Vector2.from_angle(a), LEAD + EVERY * _next)
		_next += 1
	if tier == 2 and not _packed and t >= _last_start() + 0.1:
		_packed = true
		var dir := Vector2.from_angle((0.4636 if rng.randf() < 0.5 else -0.4636) + (PI if rng.randf() < 0.5 else 0.0))
		for i in PACK:
			_add_run(_goal(0) + dir.orthogonal() * PACK_GAP * (i - (PACK - 1) * 0.5), dir, _last_start() + 0.1 + PACK_WAIT + 0.25)
	for run in _runs:
		if t >= run.at and run.body == null:
			run.body = Node2D.new()
			run.hound = ActorSprite.create(&"board_hound")
			# The pack goes abreast: heard once, from the middle.
			var i := _runs.find(run)
			if i < _singles:
				sound(&"sig_hound", run.a.lerp(run.b, 0.3))
			elif i == _singles + PACK / 2:
				sound(&"sig_pack", run.a.lerp(run.b, 0.3))
			run.body.add_child(run.hound)
			run.hound.set_facing(run.b - run.a)
			run.hound.play(&"run")
			keep(run.body)
		if run.body:
			run.body.position = _hound_at(run, t)
			run.body.visible = run.body.position.distance_to(run.b) > 2.0
			run.hound.advance(delta * 1.6)


func _paint(ci: Node2D) -> void:
	for run in _runs:
		var at := _hound_at(run, t)
		if at.distance_to(run.b) < 2.0:
			continue
		var k := warn(run.at, LEAD)
		fill(ci, lane(at, run.b, HALF), Color(WARN, 0.12 + 0.2 * k))
		fill(ci, lane(run.a, run.a.lerp(run.b, k), HALF), Color(WARN, 0.16 if t < run.at else 0.0))
		edge(ci, lane(at, run.b, HALF), Color(1.0, 0.4, 0.3, 0.35 + 0.45 * k))
