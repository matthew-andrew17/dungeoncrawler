extends BossSignature
## The Founder: he declares the floor open. Ribbons are strung across it, the scissors run the length of each
## one, and when the last is cut the ground under every ribbon opens. Keep off the ribbons and stand between
## them. From half health a second set goes up crosswise while the first is still closing.

const LEAD := 1.15
const STAGGER := 0.32
## Cells a second the scissors run.
const SPEED := 13.0
const BLADES := 15.0
## From the last cut to the ground opening.
const HOLD := 0.75
const OPEN := 0.4
## Cells either side of a ribbon that go.
const HALF := 1.1
const SPACING := 4.0
const CLOSING := 0.6

## {along_x, start, lines: cell coordinate of each ribbon, open: when the ground goes, cut: ribbons begun, opened}
var _sets: Array[Dictionary] = []


func _begin() -> void:
	look_ahead = 1.2
	var first := rng.randf() < 0.5
	_string_up(first, 0.0)
	if tier == 2:
		_string_up(not first, float(_sets[0].open) - 0.1)
	duration = float(_sets[-1].open) + OPEN + CLOSING


func _string_up(along_x: bool, start: float) -> void:
	var from := bounds.position.y if along_x else bounds.position.x
	var size := bounds.size.y if along_x else bounds.size.x
	var lines := PackedFloat32Array()
	var count := maxi(2, floori((size - 1) / SPACING))
	var margin := (size - 1 - (count - 1) * SPACING) * 0.5
	var shift := rng.randf_range(-minf(margin, 0.8), minf(margin, 0.8))
	for i in count:
		lines.append(from + margin + shift + i * SPACING)
	var run := _length(along_x) / SPEED
	_sets.append({"along_x": along_x, "start": start, "lines": lines, "open": start + LEAD + (count - 1) * STAGGER + run + HOLD, "cut": 0, "opened": false, "pieces": []})


func _length(along_x: bool) -> float:
	return float(bounds.size.x if along_x else bounds.size.y) - 1.0


## A point on ribbon `i`, `s` cells along (every other one is cut from the far end).
func _on(ribbons: Dictionary, i: int, s: float) -> Vector2:
	var length := _length(ribbons.along_x)
	var along := s if i % 2 == 0 else length - s
	var line: float = ribbons.lines[i]
	return from_grid(Vector2(bounds.position.x + along, line) if ribbons.along_x else Vector2(line, bounds.position.y + along))


func _run(ribbons: Dictionary, i: int, time: float) -> float:
	return (time - float(ribbons.start) - LEAD - i * STAGGER) * SPEED


func hits_at(p: Vector2, time: float) -> bool:
	var g := to_grid(p)
	for ribbons in _sets:
		var across := g.y if ribbons.along_x else g.x
		var opening := time >= float(ribbons.open) and time < float(ribbons.open) + OPEN
		for i in (ribbons.lines as PackedFloat32Array).size():
			if opening and absf(across - float(ribbons.lines[i])) < HALF:
				return true
			var s := _run(ribbons, i, time)
			if s >= 0.0 and s <= _length(ribbons.along_x) and p.distance_to(_on(ribbons, i, s)) < BLADES:
				return true
	return false


func push_from(p: Vector2) -> Vector2:
	return p + Vector2(0, 8)


func _step(_delta: float) -> void:
	for ribbons in _sets:
		var pieces: Array = ribbons.pieces
		var length := _length(ribbons.along_x)
		for i in (ribbons.lines as PackedFloat32Array).size():
			var s := _run(ribbons, i, t)
			if s >= 0.0 and i >= int(ribbons.cut):
				ribbons.cut = i + 1
				pieces.append(piece(&"scissors_a", _on(ribbons, i, 0.0), 8.0))
				sound(&"sig_scissors", _on(ribbons, i, length * 0.5))
			if i < pieces.size() and is_instance_valid(pieces[i]):
				var blades := pieces[i] as BossPiece
				if s > length:
					blades.queue_free()
				else:
					blades.position = _on(ribbons, i, s)
					blades.look = &"scissors_a" if int(t * 12.0) % 2 == 0 else &"scissors_b"
		if not ribbons.opened and t >= float(ribbons.open):
			ribbons.opened = true
			thump(boss.global_position, &"sig_opening", 5.0)


func _band(ribbons: Dictionary, i: int, half: float) -> PackedVector2Array:
	var line: float = ribbons.lines[i]
	var a := -0.5
	var b := _length(ribbons.along_x) + 0.5
	var pts := PackedVector2Array()
	for corner: Vector2 in [Vector2(a, -half), Vector2(b, -half), Vector2(b, half), Vector2(a, half)]:
		pts.append(from_grid(Vector2(bounds.position.x + corner.x, line + corner.y) if ribbons.along_x else Vector2(line + corner.y, bounds.position.y + corner.x)))
	return pts


func _paint(ci: Node2D) -> void:
	for ribbons in _sets:
		var up := clampf((t - float(ribbons.start)) / 0.5, 0.0, 1.0)
		if up <= 0.0:
			continue
		var open: float = ribbons.open
		var length := _length(ribbons.along_x)
		for i in (ribbons.lines as PackedFloat32Array).size():
			if t >= open:
				# Gone: a slot straight down, closing again from both sides.
				var gape := 1.0 - clampf((t - open - OPEN) / CLOSING, 0.0, 1.0)
				fill(ci, _band(ribbons, i, HALF * gape), Color(0.03, 0.02, 0.05, 0.96))
				fill(ci, _band(ribbons, i, HALF * 0.5 * gape), Color(0.5, 0.12, 0.08, 0.7))
				edge(ci, _band(ribbons, i, HALF * gape), Color(0.62, 0.6, 0.66, 0.9), 2.0)
				continue
			var soon := clampf(1.0 - (open - t) / 1.6, 0.0, 1.0)
			fill(ci, _band(ribbons, i, HALF), Color(WARN, (0.1 + 0.28 * soon) * up))
			edge(ci, _band(ribbons, i, HALF), Color(WARN, (0.35 + 0.55 * soon) * up))
			# The ribbon: whole ahead of the scissors, curling away behind them.
			var s := clampf(_run(ribbons, i, t), 0.0, length)
			var from := _on(ribbons, i, s)
			var to := _on(ribbons, i, lerpf(s, length, up))
			if from.distance_to(to) > 2.0:
				fill(ci, lane(from, to, 5.0), Color(0.45, 0.03, 0.08, 0.95))
				fill(ci, lane(from, to, 3.5), Color(0.86, 0.12, 0.18, 0.95))
				fill(ci, lane(from + Vector2(0, -1), to + Vector2(0, -1), 1.0), Color(1.0, 0.55, 0.5, 0.95))
			if s < length * 0.5 and up >= 1.0:
				var mid := _on(ribbons, i, length * 0.5)
				for side: float in [-1.0, 1.0]:
					fill(ci, slice(mid + Vector2(7.0 * side, -2), 0.0, TAU, 6.0), Color(0.7, 0.06, 0.12))
					fill(ci, slice(mid + Vector2(7.0 * side, -2), 0.0, TAU, 3.0), Color(0.95, 0.3, 0.32))
				fill(ci, slice(mid, 0.0, TAU, 3.5), Color(1.0, 0.8, 0.35))
