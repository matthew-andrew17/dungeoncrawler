extends BossSignature
## The Dock Master: the night shift's freight comes through. A wall of crates slides across the whole
## arena with one gap in it (the lane marked clear on the floor); at half health three walls, from three sides.
## The Dock Master stays on the clock and keeps walking.

const LEAD := 1.25
const EVERY := 2.35
## Cells a second.
const SPEED := 5.6
const GAP_CELLS := 3
const THICK := 0.62

## One wall: start time, axis (0 = along x), sign, first clear cell, its crates.
class Row:
	var at := 0.0
	var axis := 0
	var forward := true
	## -1 until its lane goes up on the floor.
	var gap := -1
	var crates: Array[BossPiece] = []

var _rows: Array[Row] = []


func _begin() -> void:
	roots_boss = false
	var first := rng.randi() % 4
	for i in (3 if tier == 2 else 1):
		var row := Row.new()
		row.at = LEAD + EVERY * i
		row.axis = (first + i) % 2
		row.forward = (first + i) % 4 < 2
		_rows.append(row)
		duration = row.at + (_length(row) + 1.0) / SPEED


## Clears a lane near whoever the Dock Master is after, but never the one they're already standing in.
func _open_lane(row: Row) -> void:
	var goal := boss.target.global_position if is_instance_valid(boss.target) else boss.global_position
	var stands := _along(row, to_grid(goal)).y
	var picks: Array[int] = []
	for g in range(1, _across(row) - GAP_CELLS):
		var off := absf(g + (GAP_CELLS - 1) * 0.5 - stands)
		if off >= 2.0 and off <= 5.5:
			picks.append(g)
	row.gap = picks[rng.randi() % picks.size()] if not picks.is_empty() else maxi(1, _across(row) / 2 - 1)


func _length(row: Row) -> float:
	return float(bounds.size.x if row.axis == 0 else bounds.size.y)


## Cells into the arena the wall has come (measured from its own side).
func _front(row: Row, time: float) -> float:
	return (time - row.at) * SPEED - 0.5


## Grid point -> (how far along the wall's way, which cell of the wall).
func _along(row: Row, g: Vector2) -> Vector2:
	var local := g - Vector2(bounds.position)
	var way := local.x if row.axis == 0 else local.y
	return Vector2(way if row.forward else _length(row) - 1.0 - way, local.y if row.axis == 0 else local.x)


func _cell(row: Row, way: float, lane_: float) -> Vector2:
	var w := way if row.forward else _length(row) - 1.0 - way
	return Vector2(bounds.position) + (Vector2(w, lane_) if row.axis == 0 else Vector2(lane_, w))


func _clear(row: Row, lane_: float) -> bool:
	return lane_ > row.gap - 0.6 and lane_ < row.gap + GAP_CELLS - 0.4


func hits_at(p: Vector2, time: float) -> bool:
	var g := to_grid(p)
	for row in _rows:
		var front := _front(row, time)
		if row.gap < 0 or front < -0.5 or front > _length(row) - 0.5:
			continue
		var a := _along(row, g)
		if absf(a.x - front) < THICK and not _clear(row, a.y) and a.y > -0.7 and a.y < _across(row) - 0.3:
			return true
	return false


func _across(row: Row) -> int:
	return bounds.size.y if row.axis == 0 else bounds.size.x


func push_from(p: Vector2) -> Vector2:
	for row in _rows:
		var front := _front(row, t)
		if absf(_along(row, to_grid(p)).x - front) < THICK + 0.1:
			return p - (from_grid(_cell(row, 1.0, 0.0)) - from_grid(_cell(row, 0.0, 0.0)))
	return super(p)


func _step(_delta: float) -> void:
	for row in _rows:
		if row.gap < 0:
			if t < row.at - LEAD:
				continue
			_open_lane(row)
		var front := _front(row, t)
		if front >= -0.5 and row.crates.is_empty():
			thump(from_grid(Vector2(bounds.position) + Vector2(bounds.size) * 0.5), &"sig_freight")
			for c in _across(row):
				if not _clear(row, c):
					row.crates.append(piece(&"crate" if (c * 7 + row.gap) % 3 else &"flat_pack", Vector2.ZERO, 0.0))
		var i := 0
		for c in _across(row):
			if _clear(row, c) or i >= row.crates.size():
				continue
			var at := from_grid(_cell(row, front, c))
			row.crates[i].position = at
			row.crates[i].visible = front <= _length(row) - 0.5 and is_floor(at)
			i += 1


func _paint(ci: Node2D) -> void:
	for row in _rows:
		var k := warn(row.at, LEAD)
		var front := _front(row, t)
		if row.gap < 0 or front > _length(row):
			continue
		var from := maxf(front, -0.5)
		var to := _length(row) - 0.5
		for part: Vector2 in [Vector2(-0.5, row.gap - 0.5), Vector2(row.gap + GAP_CELLS - 0.5, _across(row) - 0.5)]:
			if part.y - part.x > 0.1:
				fill(ci, _quad(row, from, to, part.x, part.y), Color(WARN, 0.08 + 0.14 * k))
		fill(ci, _quad(row, from, to, row.gap - 0.5, row.gap + GAP_CELLS - 0.5), Color(SAFE, 0.1 + 0.12 * k))
		edge(ci, _quad(row, from, to, row.gap - 0.5, row.gap + GAP_CELLS - 0.5), Color(SAFE, 0.6 * k))
		# Chevrons run the way the freight will.
		var step := fposmod(t * 3.0, 3.0)
		var w := from + step
		while w < to - 0.5:
			for c in range(1, _across(row), 3):
				if not _clear(row, c):
					ci.draw_polyline(PackedVector2Array([from_grid(_cell(row, w, c - 0.4)), from_grid(_cell(row, w + 0.45, c)),
						from_grid(_cell(row, w, c + 0.4))]), Color(1.0, 0.75, 0.25, 0.55 * k), 1.5)
			w += 3.0


func _quad(row: Row, w0: float, w1: float, c0: float, c1: float) -> PackedVector2Array:
	return PackedVector2Array([from_grid(_cell(row, w0, c0)), from_grid(_cell(row, w1, c0)), from_grid(_cell(row, w1, c1)),
		from_grid(_cell(row, w0, c1))])
