extends BossSignature
## Lady Hollowmere: sign here. Her fountain pen comes off the desk and writes after you; the ink bites and stays
## where it was written, so where you run is where you can't stand later. When the signature is
## done, every line of it is witnessed at once. A second pen takes over at half health, from her other side, and she
## doesn't stop walking for either.

const LEAD := 0.8
const SPEED := 66.0
## Each hand writes this long; the second starts when the first is done.
const HAND := 2.7
const SECOND := 2.8
const NIB := 11.0
const INK := 7.0
const SPACING := 8.0
## Ink is wet for a beat before it bites (so the pen's own tail never catches you mid-turn).
const DRY := 0.25
const WITNESS := 1.0
const BURST := 16.0
const BITE := 0.15

var _write := HAND
var _pens: Array[BossPiece] = []
var _at: PackedVector2Array = []
var _heading: PackedVector2Array = []
var _ink: PackedVector2Array = []
var _ink_at: PackedFloat32Array = []
## Where a line starts anew, so the two hands aren't joined up.
var _hand: PackedInt32Array = []
var _burst := false
## How many hands have been heard starting to write.
var _heard := 0


func _begin() -> void:
	roots_boss = false
	look_ahead = 1.6
	_write = HAND + SECOND * (tier - 1)
	duration = LEAD + _write + WITNESS + 0.4
	for i in tier:
		var side := Vector2(-26.0 if i == 0 else 26.0, 0.0)
		_at.append(boss.global_position + side)
		_heading.append(side.normalized())
		_pens.append(piece(&"pen", _at[i], 6.0))


func _witness_at() -> float:
	return LEAD + _write + WITNESS


func _writes(hand: int, time: float) -> bool:
	return time >= LEAD + SECOND * hand and time < LEAD + SECOND * hand + HAND


func hits_at(p: Vector2, time: float) -> bool:
	if time >= _witness_at():
		if time < _witness_at() + BITE:
			for q in _ink:
				if p.distance_to(q) < BURST:
					return true
		return false
	if time >= LEAD and time < LEAD + _write:
		for i in _at.size():
			if _writes(i, time) and p.distance_to(_at[i] + _heading[i] * SPEED * maxf(time - t, 0.0)) < NIB:
				return true
	for i in _ink.size():
		if time >= _ink_at[i] + DRY and p.distance_to(_ink[i]) < INK:
			return true
	return false


func push_from(p: Vector2) -> Vector2:
	var best := boss.global_position
	for q in _at:
		if p.distance_to(q) < p.distance_to(best):
			best = q
	return best


func _step(delta: float) -> void:
	var players := PlayerRegistry.get_alive_players()
	if _heard < _at.size() and _writes(_heard, t):
		sound(&"sig_pen", _at[_heard])
		_heard += 1
	for i in _at.size():
		if _writes(i, t) and not players.is_empty():
			# Two pens on one contestant come at them from two sides.
			var who := players[i % players.size()] as Node2D
			var goal := who.global_position
			var turn := 3.2 * delta * (1.0 if i == 0 else 0.85)
			_heading[i] = _heading[i].rotated(clampf(_heading[i].angle_to(goal - _at[i]), -turn, turn))
			var next := _at[i] + _heading[i] * SPEED * delta
			_at[i] = next
			if is_floor(next) and (_last(i) == Vector2.INF or _last(i).distance_to(next) >= SPACING):
				_ink.append(next)
				_ink_at.append(t)
				_hand.append(i)
		_pens[i].position = _at[i]
		_pens[i].lift = absf(sin(t * 14.0)) * 3.0 if _writes(i, t) else 14.0 * clampf(1.0 - t / LEAD, 0.0, 1.0) + (22.0 * clampf(t - LEAD - SECOND * i - HAND, 0.0, 1.0) if t > LEAD else 0.0)
	if not _burst and t >= _witness_at():
		_burst = true
		thump(boss.global_position, &"sig_witness", 3.5)


func _last(hand: int) -> Vector2:
	for i in range(_ink.size() - 1, -1, -1):
		if _hand[i] == hand:
			return _ink[i]
	return Vector2.INF


func _paint(ci: Node2D) -> void:
	var ending := warn(_witness_at(), WITNESS)
	var after := t - _witness_at()
	if ending > 0.0:
		for q in _ink:
			if after >= 0.0:
				FastDraw.disc(ci, q, BURST, Color(0.85, 0.3, 0.45, 0.35 * clampf(1.0 - after / 0.35, 0.0, 1.0)))
			else:
				FastDraw.disc(ci, q, BURST * (0.5 + 0.5 * ending), Color(WARN, 0.05 + 0.05 * ending))
	var last := [Vector2.INF, Vector2.INF]
	for i in _ink.size():
		var from: Vector2 = last[_hand[i]]
		if from != Vector2.INF and from.distance_to(_ink[i]) < SPACING * 2.5:
			ci.draw_line(from, _ink[i], Color(0.42, 0.06, 0.18, 0.9), INK * 1.1)
			ci.draw_line(from + Vector2(0, -1), _ink[i] + Vector2(0, -1), Color(0.78, 0.2, 0.34, 0.9), 2.0)
		FastDraw.disc(ci, _ink[i], INK * 0.6, Color(0.42, 0.06, 0.18, 0.9))
		last[_hand[i]] = _ink[i]
	if t < LEAD:
		for q in _at:
			FastDraw.ring(ci, q, NIB, Color(WARN, 0.9), 1.0)
