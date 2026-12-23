extends BossSignature
## The Topiary Dragon: it puts roots down. Rings of thorn grow outward from it one after another, each
## with three gaps clipped in it, and the gaps never line up: thread them. Two rings, then four at half height.

const LEAD := 1.05
const EVERY := 1.5
const SPEED := 64.0
const FROM := 30.0
const TO := 230.0
const HALF := 7.0
const GAPS := 3
const GAP := 0.4
const TOOTH := 16.0

var _center := Vector2.ZERO
var _rings := 2
## Each ring's first gap; the others are spread evenly round it.
var _gaps: PackedFloat32Array = []
var _thorns: Array = []


func _begin() -> void:
	# Backing off only puts it off until the wall: read far enough ahead to thread a gap.
	look_ahead = 2.0
	_center = boss.global_position
	_rings = 4 if tier == 2 else 2
	var a := boss.facing.angle() + (0.7 if rng.randf() < 0.5 else -0.7)
	var way := 1.0 if rng.randf() < 0.5 else -1.0
	for i in _rings:
		_gaps.append(a)
		_thorns.append([] as Array[BossPiece])
		a += way * rng.randf_range(0.45, 0.7)
		if rng.randf() < 0.3:
			way = -way
	duration = _start(_rings - 1) + (TO - FROM) / SPEED


func _start(ring: int) -> float:
	return LEAD + EVERY * ring


func _radius(ring: int, time: float) -> float:
	return FROM + (time - _start(ring)) * SPEED


## Half the gap's angle at a radius: never less than room to walk through.
func _gap(r: float) -> float:
	return maxf(GAP, 19.0 / maxf(r, 1.0))


func _open(ring: int, a: float, r: float) -> bool:
	var each := TAU / GAPS
	return absf(fposmod(a - _gaps[ring] + each * 0.5, each) - each * 0.5) < _gap(r)


func hits_at(p: Vector2, time: float) -> bool:
	var d := p - _center
	for i in _rings:
		if time < _start(i):
			return false
		var r := _radius(i, time)
		if r < TO and absf(d.length() - r) < HALF and not _open(i, d.angle(), r):
			return true
	return false


func _step(_delta: float) -> void:
	for i in _rings:
		if t < _start(i):
			return
		var r := _radius(i, t)
		var list: Array[BossPiece] = _thorns[i]
		if r >= TO:
			for th in list:
				th.visible = false
			continue
		if list.is_empty():
			thump(_center, &"sig_thorns", 1.5)
		# The ring gains clumps as it widens; each clump keeps its number, so they fan out evenly.
		var n := int(TAU * r / TOOTH)
		while list.size() < n:
			list.append(piece([&"thorns_a", &"thorns_b", &"thorns_c"][list.size() % 3], _center, 0.0))
		for k in list.size():
			var a := TAU * k / list.size()
			var at := _center + Vector2.from_angle(a) * r
			list[k].position = at
			list[k].visible = is_floor(at) and not _open(i, a, r)
			list[k].grown = 0.85 + 0.15 * sin(t * 9.0 + k * 1.7)


func _paint(ci: Node2D) -> void:
	for i in _rings:
		var k := warn(_start(i), LEAD)
		if k <= 0.0:
			continue
		var r := maxf(_radius(i, t), FROM)
		if r >= TO:
			continue
		for n in GAPS:
			var g := _gaps[i] + TAU * n / GAPS
			var h := _gap(r)
			# The way through, a little ahead of the ring.
			fill(ci, slice(_center, g - h, g + h, r + 26.0, maxf(r - 6.0, 4.0)), Color(SAFE, 0.2 * k))
			fill(ci, slice(_center, g + h, g + TAU / GAPS - h, r + HALF + 8.0, maxf(r - HALF, 4.0)), Color(WARN, 0.1 + 0.16 * k))
