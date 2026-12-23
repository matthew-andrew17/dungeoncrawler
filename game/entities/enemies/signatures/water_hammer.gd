extends BossSignature
## Head Keeper Penstock: he shuts every valve at once. The pipes under the floor show through, elbowing out
## from him to wherever you are, and a knock runs along them, bursting each joint it passes. Step off the
## pipework and it goes by. From half health there are more pipes, and the knock comes back.

const LEAD := 1.25
## Cells a second the knock covers.
const SPEED := 9.0
const PAUSE := 0.8
const JOINT_EVERY := 2.0
const PIPE := 9.0
const JOINT := 21.0
const KNOCK := 0.11
const BURST := 0.3

## Straight runs in cells: {a, b, from: how far along the pipework `a` is}.
var _runs: Array[Dictionary] = []
## Joints: {at (world), from, blown: how many times it has burst}.
var _joints: Array[Dictionary] = []
var _longest := 0.0


func _begin() -> void:
	look_ahead = 1.3
	sound(&"sig_valves", boss.global_position)
	var c := Vector2(map.world_to_cell(boss.global_position))
	# One main to everyone in the room, by way of an elbow, and on to the wall.
	for p in PlayerRegistry.get_alive_players():
		_main_to(c, to_grid((p as Node2D).global_position).round())
	var spare := 1 if tier == 1 else 3
	for i in spare:
		_main_to(c, c + Vector2(rng.randi_range(2, 5) * (1 if (i + tier) % 2 == 0 else -1), rng.randi_range(2, 5) * (1 if i < 2 else -1)))
	duration = LEAD + _longest / SPEED + BURST + 0.1
	if tier == 2:
		duration += PAUSE + _longest / SPEED


func _main_to(from: Vector2, to: Vector2) -> void:
	var across := rng.randf() < 0.5
	var elbow := Vector2(to.x, from.y) if across else Vector2(from.x, to.y)
	var way := (to - elbow).sign()
	if way == Vector2.ZERO:
		way = (elbow - from).sign()
	var end := to
	while bounds.has_point(Vector2i(end + way)) and way != Vector2.ZERO:
		end += way
	var first := from.distance_to(elbow)
	_lay(from, elbow, 0.0)
	_lay(elbow, end, first)
	if first > 0.5:
		_add_joint(elbow, first)
	# Tees off the main, so the way out isn't always the same step.
	if tier == 2:
		var side := Vector2(way.y, way.x) * (1.0 if rng.randf() < 0.5 else -1.0)
		var tee := elbow + way * 2.0
		if elbow.distance_to(end) > 3.0:
			_lay(tee, tee + side * 4.0, first + 2.0)


func _lay(a: Vector2, b: Vector2, from: float) -> void:
	var length := a.distance_to(b)
	if length < 0.5:
		return
	_runs.append({"a": from_grid(a), "b": from_grid(b), "from": from, "cells": length})
	_longest = maxf(_longest, from + length)
	var d := JOINT_EVERY
	while d <= length + 0.1:
		_add_joint(a.lerp(b, d / length), from + d)
		d += JOINT_EVERY


func _add_joint(g: Vector2, from: float) -> void:
	var at := from_grid(g)
	if not is_floor(at):
		return
	for j in _joints:
		if (j.at as Vector2).distance_to(at) < 10.0:
			return
	_joints.append({"at": at, "from": from, "blown": 0})


## When the knock passes a spot this far along: out, and (tier 2) back.
func _passes(from: float) -> PackedFloat32Array:
	var out := PackedFloat32Array([LEAD + from / SPEED])
	if tier == 2:
		out.append(LEAD + _longest / SPEED + PAUSE + (_longest - from) / SPEED)
	return out


func hits_at(p: Vector2, time: float) -> bool:
	if time < LEAD:
		return false
	for j in _joints:
		if p.distance_to(j.at) < JOINT:
			for at in _passes(j.from):
				if time >= at and time < at + BURST:
					return true
	for r in _runs:
		var a: Vector2 = r.a
		var b: Vector2 = r.b
		var near := Geometry2D.get_closest_point_to_segment(p, a, b)
		if p.distance_to(near) < PIPE:
			var from := float(r.from) + float(r.cells) * a.distance_to(near) / a.distance_to(b)
			for at in _passes(from):
				if absf(time - at) < KNOCK:
					return true
	return false


func push_from(p: Vector2) -> Vector2:
	var best := boss.global_position
	for j in _joints:
		if (j.at as Vector2).distance_to(p) < best.distance_to(p):
			best = j.at
	return best


func _step(_delta: float) -> void:
	for j in _joints:
		var at := _passes(j.from)
		if int(j.blown) < at.size() and t >= at[int(j.blown)]:
			j.blown = int(j.blown) + 1
			var jet := piece(&"joint_a" if int(float(j.from)) % 4 < 2 else &"joint_b", j.at, 0.0)
			jet.grown = 0.2
			var tw := jet.create_tween()
			tw.tween_property(jet, "grown", 1.0, 0.07)
			tw.tween_interval(BURST - 0.1)
			tw.tween_property(jet, "grown", 0.0, 0.2)
			if int(j.blown) == 1 or fmod(float(j.from), 4.0) < 0.1:
				thump(j.at, &"sig_joint", 1.2)


func _paint(ci: Node2D) -> void:
	var k := warn(LEAD, LEAD)
	if k <= 0.0:
		return
	var fade := clampf((duration - t) / 0.3, 0.0, 1.0)
	# The pipe itself: painted along the floor, a lit edge on top.
	for r in _runs:
		var a: Vector2 = r.a
		var b: Vector2 = (r.a as Vector2).lerp(r.b, minf(1.0, k * 2.0))
		if a.distance_to(b) < 2.0:
			continue
		fill(ci, lane(a, b, 5.0), Color(0.1, 0.12, 0.15, 0.85 * fade))
		fill(ci, lane(a, b, 3.5), Color(0.36, 0.44, 0.48, 0.9 * fade))
		fill(ci, lane(a + Vector2(0, -1.5), b + Vector2(0, -1.5), 1.0), Color(0.66, 0.76, 0.78, 0.9 * fade))
	for j in _joints:
		var at: Vector2 = j.at
		var passes := _passes(j.from)
		var next := INF
		for w in passes:
			if t < w:
				next = minf(next, w - t)
		var hot := 0.0 if next == INF else clampf(1.0 - next / 1.3, 0.0, 1.0)
		if next != INF:
			var ring := slice(at, 0.0, TAU, JOINT)
			fill(ci, ring, Color(WARN, (0.1 + 0.26 * hot) * k * fade))
			edge(ci, ring, Color(WARN, (0.3 + 0.6 * hot) * k * fade))
		fill(ci, slice(at, 0.0, TAU, 7.0), Color(0.12, 0.14, 0.17, k * fade))
		fill(ci, slice(at, 0.0, TAU, 5.0), Color(0.56, 0.62, 0.66, k * fade).lerp(Color(1.0, 0.45, 0.3, k * fade), hot))
	# The knock itself: a white bulge running along.
	for r in _runs:
		for n in 2 if tier == 2 else 1:
			var from := (t - LEAD) * SPEED if n == 0 else _longest - (t - LEAD - _longest / SPEED - PAUSE) * SPEED
			var s := (from - float(r.from)) / float(r.cells)
			if s >= 0.0 and s <= 1.0:
				var at := (r.a as Vector2).lerp(r.b, s)
				fill(ci, slice(at, 0.0, TAU, 8.0), Color(0.85, 0.97, 1.0, 0.95))
