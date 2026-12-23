extends BossSignature
## Gordon on the reach truck: the three-point turn. He drives leg after leg without stopping, each one
## painted before he takes it and re-aimed at whoever is nearest, and sheds a flat-pack where he turns.
## Two legs at first, five at half health.

const LEAD := 1.0
const SPEED := 300.0
const TURN := 0.42
const HALF := 17.0
const LEG_MIN := 60.0
const LEG_MAX := 190.0
const BLAST := 25.0
const BITE := 0.14

## Corners of the drive so far, and when he sets off from / arrives at each.
var _points: PackedVector2Array = []
var _leaves: Array[float] = []
var _arrives: Array[float] = []
var _legs := 2
var _dropped := 0
## The leg he was last heard setting off on.
var _heard := 0
var _packs: Array[BossPiece] = []


func _begin() -> void:
	_legs = 5 if tier == 2 else 2
	_points = [boss.global_position]
	_arrives = [0.0]
	_leaves = [LEAD]
	duration = 60.0
	_add_leg()
	_add_leg()


func _add_leg() -> void:
	var from := _points[-1]
	var goal := boss.target.global_position if is_instance_valid(boss.target) else from + Vector2.RIGHT * 80.0
	var best := from
	var best_score := -INF
	for i in 24:
		var dir := (goal - from).normalized().rotated(TAU * i / 24.0)
		var reach := boss.reach_from(from, dir, LEG_MAX)
		if reach < LEG_MIN:
			continue
		var end := from + dir * reach
		if not is_floor(end):
			continue
		var score := -to_lane(goal, from, end) + reach * 0.1
		if score > best_score:
			best_score = score
			best = end
	_points.append(best)
	_arrives.append(_leaves[-1] + from.distance_to(best) / SPEED)
	_leaves.append(_arrives[-1] + TURN)
	if _points.size() > _legs:
		duration = _arrives[-1] + 0.4


func _leg_at(time: float) -> int:
	for i in range(1, _points.size()):
		if time >= _leaves[i - 1] and time < _arrives[i]:
			return i
	return 0


func _spot(time: float) -> Vector2:
	for i in range(1, _points.size()):
		if time < _leaves[i - 1]:
			return _points[i - 1]
		if time < _arrives[i]:
			return _points[i - 1].lerp(_points[i], (time - _leaves[i - 1]) / maxf(_arrives[i] - _leaves[i - 1], 0.01))
	return _points[-1]


func hits_at(p: Vector2, time: float) -> bool:
	if _leg_at(time) > 0 and p.distance_to(boss.global_position if absf(time - t) < 0.01 else _spot(time)) < HALF:
		return true
	for i in range(1, _points.size()):
		if time >= _arrives[i] and time < _arrives[i] + BITE and p.distance_to(_points[i]) < BLAST:
			return true
	return false


func boss_velocity(delta: float) -> Vector2:
	var leg := _leg_at(t)
	if leg > 0:
		boss.facing = (_points[leg] - _points[leg - 1]).normalized()
	return ((_spot(t) - boss.global_position) / maxf(delta, 0.001)).limit_length(SPEED * 1.6)


func _step(_delta: float) -> void:
	# He's under way on a leg: the one after next goes up on the floor.
	var leg := _leg_at(t)
	if leg > _heard:
		_heard = leg
		sound(&"sig_truck", boss.global_position)
	if leg > 0 and _points.size() <= _legs and leg >= _points.size() - 2:
		_add_leg()
	for i in range(1, _points.size()):
		if i > _dropped and t >= _arrives[i]:
			_dropped = i
			thump(_points[i], &"sig_flat_pack", 3.0)
			_packs.append(piece(&"flat_pack", _points[i] + Vector2(0, -6)))


func _paint(ci: Node2D) -> void:
	for i in range(1, _points.size()):
		if t > _arrives[i] + 0.25:
			continue
		var k := clampf((t - (_arrives[i - 1] if i > 1 else 0.0)) / maxf(_leaves[i - 1] - (_arrives[i - 1] if i > 1 else 0.0), 0.01), 0.0, 1.0)
		var a := _points[i - 1]
		var b := _points[i]
		if t < _arrives[i]:
			fill(ci, lane(a, b, HALF), Color(WARN, 0.12 + 0.2 * k))
			fill(ci, lane(a, a.lerp(b, k), HALF), Color(WARN, 0.18))
			edge(ci, lane(a, b, HALF), Color(1.0, 0.7, 0.2, 0.4 + 0.5 * k))
			FastDraw.ring(ci, b, BLAST, Color(1.0, 0.7, 0.2, 0.8), 1.5)
		else:
			FastDraw.disc(ci, b, BLAST, Color(1.0, 0.85, 0.5, 0.5))
