extends BossSignature
## The Clerk of Records: the whole floor is about to be DENIED, except for the boxes marked APPROVED.
## Stand in one. Three boxes, then at half health again with two, then with one.

const LEADS: Array[float] = [1.9, 1.55, 1.55]
const REST := 0.45
const BITE := 0.15
const BOX := 25.0
const NEAR := 34.0
const FAR := 100.0

var _rounds := 1
var _hits: Array[float] = []
## The boxes of each round (picked when the round before it lands).
var _boxes: Array[PackedVector2Array] = []
var _stamps: Array[BossPiece] = []
var _landed := 0


func _begin() -> void:
	_rounds = 3 if tier == 2 else 1
	var at := 0.0
	for i in _rounds:
		at += LEADS[i]
		_hits.append(at)
		at += REST
	duration = at
	_deal()


## Puts up the next round's boxes, each in walking distance of a contestant (everyone gets one near).
func _deal() -> void:
	var round_ := _boxes.size()
	var boxes := PackedVector2Array()
	var players := PlayerRegistry.get_alive_players()
	var want := maxi(3 - round_, 1)
	for i in maxi(want, mini(players.size(), 3)):
		var near: Vector2 = (players[i % players.size()] as Node2D).global_position if not players.is_empty() else boss.global_position
		for attempt in 40:
			var spot := near + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(NEAR, FAR - attempt)
			var crowded := false
			for b in boxes:
				crowded = crowded or b.distance_to(spot) < BOX * 2.2
			if not crowded and _roomy(spot) and spot.distance_to(boss.global_position) > 30.0 and map.has_line_of_sight(near, spot, 5.0) \
					or attempt == 39 and boxes.is_empty():
				boxes.append(spot if attempt < 39 else near)
				break
	_boxes.append(boxes)
	for b in boxes:
		var s := piece(&"stamp", b, 12.0)
		s.lift = 60.0
		_stamps.append(s)


## Open floor all round, so no box is half under a wall.
func _roomy(spot: Vector2) -> bool:
	for off: Vector2 in [Vector2.ZERO, Vector2(BOX, 0), Vector2(-BOX, 0), Vector2(0, BOX * 0.7), Vector2(0, -BOX * 0.7)]:
		if not is_floor(spot + off):
			return false
	return true


func hits_at(p: Vector2, time: float) -> bool:
	for i in _boxes.size():
		if time >= _hits[i] and time < _hits[i] + BITE:
			for b in _boxes[i]:
				if p.distance_to(b) < BOX:
					return false
			return Geometry2D.is_point_in_polygon(p, clip)
	return false


func push_from(p: Vector2) -> Vector2:
	return p + Vector2(0, -4)


func _step(_delta: float) -> void:
	for s in _stamps:
		# The stamp comes down, marks the box and lifts away.
		s.lift = maxf(0.0, s.lift - 9.0) if s.shadow > 0.0 else s.lift + 6.0
		if s.lift <= 0.0 and s.shadow > 0.0:
			s.shadow = 0.0
			sound(&"sig_stamp", s.global_position)
		s.visible = s.lift < 90.0
	if _landed < _rounds and t >= _hits[_landed]:
		_landed += 1
		thump(boss.global_position, &"sig_denied", 4.0)
	if _boxes.size() < _rounds and t >= _hits[_boxes.size() - 1] + BITE:
		_deal()


func _paint(ci: Node2D) -> void:
	for i in _boxes.size():
		var after := t - _hits[i]
		if after > 0.4:
			continue
		var k := warn(_hits[i], LEADS[i])
		if after < 0.0:
			fill(ci, clip, Color(WARN, 0.08 + 0.2 * k))
			# DENIED, all over the form, until the pattern fills in.
			for gx in range(1, bounds.size.x, 4):
				for gy in range(1, bounds.size.y, 4):
					var at := from_grid(Vector2(bounds.position) + Vector2(gx, gy))
					if is_floor(at):
						stencil(ci, at, "DENIED", Color(1.0, 0.82, 0.74, 0.1 + 0.5 * k))
		else:
			fill(ci, clip, Color(1.0, 0.3, 0.2, 0.55 * (1.0 - after / 0.4)))
		for b in _boxes[i]:
			FastDraw.disc(ci, b, BOX, Color(0.12, 0.2, 0.15, 0.85))
			FastDraw.disc(ci, b, BOX, Color(SAFE, 0.3))
			FastDraw.ring(ci, b, BOX, SAFE, 2.0)
			FastDraw.ring(ci, b, BOX - 4.0, Color(SAFE, 0.6), 1.0)
			stencil(ci, b, "APPROVED", Color(0.75, 1.0, 0.8), 12)
