extends BossSignature
## Chair Calloway: notice to quit. The floor is divided into plots and boards go up on half of them; those are
## let, and the floor goes with them. Then the other half. From half health she clears it a row at a time as
## well, leaving one plot in each, never more than a plot from the last.

const LEAD := 1.2
const GAP := 0.75
const FALL := 0.4
const REFILL := 0.6
const ROW_GAP := 0.7
## Cells a side a plot aims for.
const PLOT := 3.2

var _nx := 4
var _ny := 4
## {at: when it goes, plots: {Vector2i: true}, said, gone, signs}
var _waves: Array[Dictionary] = []


func _begin() -> void:
	look_ahead = 1.3
	_nx = clampi(roundi(bounds.size.x / PLOT), 3, 6)
	_ny = clampi(roundi(bounds.size.y / PLOT), 3, 6)
	var odd := rng.randi() % 2
	var at := LEAD
	for n in 2:
		var plots := {}
		for x in _nx:
			for y in _ny:
				if (x + y + n + odd) % 2 == 0:
					plots[Vector2i(x, y)] = true
		_let(at, plots)
		at += LEAD + GAP * 0.5
	if tier == 2:
		var free := rng.randi_range(0, _nx - 1)
		var down := rng.randf() < 0.5
		for i in _ny:
			var y := i if down else _ny - 1 - i
			var plots := {}
			for x in _nx:
				if x != free:
					plots[Vector2i(x, y)] = true
			_let(at, plots)
			at += ROW_GAP
			free = clampi(free + (1 if rng.randf() < 0.5 else -1), 0, _nx - 1)
	duration = float(_waves[-1].at) + FALL + REFILL


func _let(at: float, plots: Dictionary) -> void:
	_waves.append({"at": at, "plots": plots, "said": false, "gone": false, "signs": []})


func _plot_at(p: Vector2) -> Vector2i:
	var g := to_grid(p) - Vector2(bounds.position) + Vector2(0.5, 0.5)
	return Vector2i(floori(g.x / bounds.size.x * _nx), floori(g.y / bounds.size.y * _ny))


func _outline(plot: Vector2i, inset: float) -> PackedVector2Array:
	var size := Vector2(float(bounds.size.x) / _nx, float(bounds.size.y) / _ny)
	var a := Vector2(bounds.position) - Vector2(0.5, 0.5) + Vector2(plot) * size + Vector2(inset, inset)
	var b := a + size - Vector2(inset, inset) * 2.0
	return PackedVector2Array([from_grid(a), from_grid(Vector2(b.x, a.y)), from_grid(b), from_grid(Vector2(a.x, b.y))])


func _middle(plot: Vector2i) -> Vector2:
	var o := _outline(plot, 0.0)
	return (o[0] + o[2]) * 0.5


func hits_at(p: Vector2, time: float) -> bool:
	for wave in _waves:
		var at: float = wave.at
		if time >= at and time < at + FALL and (wave.plots as Dictionary).has(_plot_at(p)):
			return true
	return false


func push_from(p: Vector2) -> Vector2:
	return p + Vector2(0, 8)


func _step(_delta: float) -> void:
	for wave in _waves:
		var signs: Array = wave.signs
		if not wave.said and t >= float(wave.at) - LEAD:
			wave.said = true
			sound(&"sig_notice", boss.global_position)
			for plot: Vector2i in wave.plots:
				if is_floor(_middle(plot)):
					var board := piece(&"to_let", _middle(plot), 5.0)
					board.grown = 0.0
					board.create_tween().tween_property(board, "grown", 1.0, 0.18)
					signs.append(board)
		if not wave.gone and t >= float(wave.at):
			wave.gone = true
			thump(boss.global_position, &"sig_vacant", 4.0)
			for board: Variant in signs:
				if is_instance_valid(board):
					var tw := (board as BossPiece).create_tween()
					tw.tween_property(board, "grown", 0.0, 0.2)
					tw.tween_callback((board as BossPiece).queue_free)


func _paint(ci: Node2D) -> void:
	# The survey: every boundary, in chalk, for as long as it matters.
	var chalk := clampf(t / 0.3, 0.0, 1.0) * clampf((duration - t) / 0.4, 0.0, 1.0)
	for x in _nx:
		for y in _ny:
			edge(ci, _outline(Vector2i(x, y), 0.06), Color(0.95, 0.93, 0.85, 0.35 * chalk))
	for wave in _waves:
		var k := warn(wave.at, LEAD)
		if k <= 0.0 or t > float(wave.at) + FALL + REFILL:
			continue
		for plot: Vector2i in wave.plots:
			if t < float(wave.at):
				fill(ci, _outline(plot, 0.12), Color(WARN, 0.12 + 0.3 * k))
				edge(ci, _outline(plot, 0.12), Color(WARN, 0.4 + 0.5 * k))
				# It fills from the middle as the notice runs out.
				fill(ci, _outline(plot, 0.12 + 1.4 * (1.0 - k)), Color(WARN, 0.22 * k))
			else:
				var back := clampf((t - float(wave.at) - FALL) / REFILL, 0.0, 1.0)
				fill(ci, _outline(plot, 0.12 + 1.5 * back), Color(0.03, 0.02, 0.05, 0.96))
				edge(ci, _outline(plot, 0.12 + 1.5 * back), Color(0.7, 0.56, 0.3, 0.9), 2.0)
				if back <= 0.0:
					fill(ci, _outline(plot, 0.7), Color(0.12, 0.09, 0.16, 0.9))
