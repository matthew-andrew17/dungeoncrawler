extends BossSignature
## The Gravy: down the plughole. It drains into the floor, slides after you as a stain nobody can hit, stops,
## and comes up underneath in a spout, leaving a sticky pool. Once at first, three times at half strength.

const SINK := 0.55
const CHASE := 1.05
const HOLD := 0.7
const UP := 0.75
const SPEED := 118.0
const BLAST := 36.0
const BITE := 0.16
## The pool nibbles slowly: every bite grants the usual grace, which must not cover the next spout.
const POOL_BITE := 1.2

var _dives := 1
var _spouted := 0
var _at := Vector2.ZERO
var _shown := true


func _begin() -> void:
	_dives = 3 if tier == 2 else 1
	_at = boss.global_position
	duration = _dives * _cycle()


func _cycle() -> float:
	return SINK + CHASE + HOLD + UP


func _spout_at(dive: int) -> float:
	return dive * _cycle() + SINK + CHASE + HOLD


func hits_at(p: Vector2, time: float) -> bool:
	for i in _dives:
		if time >= _spout_at(i) and time < _spout_at(i) + BITE:
			return p.distance_to(boss.global_position) < BLAST
	return false


func _tune(spec: DamageSpec) -> void:
	spec.amount *= 1.25


func boss_velocity(_delta: float) -> Vector2:
	var c := fmod(t, _cycle())
	if c < SINK or c >= SINK + CHASE or not is_instance_valid(boss.target):
		return Vector2.ZERO
	return (boss.target.global_position - boss.global_position).limit_length(20.0) / 20.0 * SPEED


func _step(_delta: float) -> void:
	var c := fmod(t, _cycle())
	_show_boss(c < SINK * 0.8 or c >= SINK + CHASE + HOLD)
	if _spouted < _dives and t >= _spout_at(_spouted):
		_spouted += 1
		var at := boss.global_position
		thump(at, &"sig_spout", 4.0)
		for k in 6:
			var s := piece(&"spout_a" if k % 2 else &"spout_b", at + Vector2.from_angle(TAU * k / 6.0) * Vector2(22.0, 13.0), 0.0)
			var tw := s.create_tween()
			s.grown = 0.2
			tw.tween_property(s, "grown", 1.0, 0.1)
			tw.tween_interval(0.12)
			tw.tween_property(s, "grown", 0.0, 0.25)
		var pool := boss.signature_spec(0.15)
		pool.knockback = 0.0
		pool.status = {"slow": 0.35, "slow_time": 0.8}
		SkillZone.ground_layer(boss.world).add_child(SkillZone.new().setup(Faction.ENEMY, at, PackedVector2Array(), BLAST * 0.8,
			5.0, POOL_BITE, pool, boss.definition.color))


func _show_boss(on: bool) -> void:
	if on != _shown:
		_shown = on
		if not on:
			sound(&"sig_drain", boss.global_position)
		boss.set_submerged(not on)


func _finish() -> void:
	if is_instance_valid(boss):
		_show_boss(true)


func _paint(ci: Node2D) -> void:
	var c := fmod(t, _cycle())
	var at := boss.global_position
	var size := 20.0
	if c < SINK:
		size *= c / SINK
	elif c >= SINK + CHASE + HOLD:
		size *= 1.0 - (c - SINK - CHASE - HOLD) / UP
	ci.draw_set_transform(at, 0.0, Vector2(1.0, 0.6))
	for k in 5:
		var o := Vector2.from_angle(TAU * k / 5.0 + t * 1.3) * size * 0.45
		FastDraw.disc(ci, o, size * (0.7 + 0.08 * sin(t * 7.0 + k * 2.0)), Color("4a2a14"))
	FastDraw.disc(ci, Vector2.ZERO, size * 0.8, Color("6e4220"))
	FastDraw.ring(ci, Vector2(0, -1), size * (0.3 + 0.3 * fmod(t * 1.5, 1.0)), Color(0.8, 0.56, 0.32, 0.7), 1.0)
	ci.draw_set_transform(Vector2.ZERO)
	var hold := clampf((c - SINK - CHASE) / HOLD, 0.0, 1.0)
	if hold > 0.0 and hold < 1.0:
		FastDraw.disc(ci, at, BLAST, Color(WARN, 0.12 + 0.15 * hold))
		FastDraw.disc(ci, at, BLAST * hold, Color(WARN, 0.25))
		FastDraw.ring(ci, at, BLAST, Color(1.0, 0.4, 0.25, 0.95), 1.5)
