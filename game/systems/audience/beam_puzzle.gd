class_name BeamPuzzle
extends RefCounted
## A `beam` quest step (QuestLog): a lamp shines along the floor grid, and mirrors that turn a quarter at a
## time have to carry its light, corner by corner, to a target. Pure state and rules, unit tested; BeamPart
## is the scene half.
##
## A mirror has one good side. Turned `t`, it faces the corner between DIRS[t] and DIRS[t + 1]: light coming in
## from either of those sides leaves by the other, and light on its back stops there.

const DIRS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const MAX_STEPS := 120

var lamp := Vector2i.ZERO
var eye := Vector2i.ZERO
var mirrors: Array[Vector2i] = []
var turns: Array[int] = []
## Something heavy standing in the light, to be shoved out of it first (null = nothing is).
var blocker: CratePuzzle
## The turns that solve it ([] if the pieces don't line up).
var answer: Array[int] = []


## `salt` decides how far off each mirror starts (never already right).
static func create(p_lamp: Vector2i, p_mirrors: Array[Vector2i], p_eye: Vector2i, salt: int = 0) -> BeamPuzzle:
	var p := BeamPuzzle.new()
	p.lamp = p_lamp
	p.mirrors = p_mirrors.duplicate()
	p.eye = p_eye
	p.answer = solution(p_lamp, p_mirrors, p_eye)
	for i in p.answer.size():
		p.turns.append((p.answer[i] + 1 + absi(hash("beam:%d:%d" % [salt, i])) % 3) % 4)
	return p


## The unit step from `a` to `b` when they share a row or a column, else zero.
static func heading(a: Vector2i, b: Vector2i) -> Vector2i:
	return (b - a).sign() if a != b and (a.x == b.x or a.y == b.y) else Vector2i.ZERO


## How each mirror must be turned for lamp -> mirrors in order -> eye; [] unless every leg runs along a row
## or a column and turns a corner at each mirror.
static func solution(p_lamp: Vector2i, p_mirrors: Array[Vector2i], p_eye: Vector2i) -> Array[int]:
	var stops: Array[Vector2i] = [p_lamp]
	stops.append_array(p_mirrors)
	stops.append(p_eye)
	var out: Array[int] = []
	for i in range(1, stops.size() - 1):
		var from := heading(stops[i], stops[i - 1])
		var to := heading(stops[i], stops[i + 1])
		var t := -1
		for k in 4:
			if (DIRS[k] == from and DIRS[(k + 1) % 4] == to) or (DIRS[k] == to and DIRS[(k + 1) % 4] == from):
				t = k
		if t < 0:
			return [] as Array[int]
		out.append(t)
	return out


## Every cell the light crosses when solved, ends included: these have to be clear floor.
static func path_cells(p_lamp: Vector2i, p_mirrors: Array[Vector2i], p_eye: Vector2i) -> Array[Vector2i]:
	var stops: Array[Vector2i] = [p_lamp]
	stops.append_array(p_mirrors)
	stops.append(p_eye)
	var out: Array[Vector2i] = [p_lamp]
	for i in range(1, stops.size()):
		var d := heading(stops[i - 1], stops[i])
		while d != Vector2i.ZERO and out[-1] != stops[i]:
			out.append(out[-1] + d)
	return out


## Where light travelling `going` leaves a mirror turned `turn`; zero when it hits the back.
static func bounce(turn: int, going: Vector2i) -> Vector2i:
	if -going == DIRS[turn % 4]:
		return DIRS[(turn + 1) % 4]
	if -going == DIRS[(turn + 1) % 4]:
		return DIRS[turn % 4]
	return Vector2i.ZERO


func turn(i: int) -> void:
	turns[i] = (turns[i] + 1) % 4


func finish() -> void:
	turns = answer.duplicate()
	if blocker and not blocker.solved():
		blocker.finish()


## Follows the light: {points: the cells it turns or stops at, lamp first; hit: whether that ends at the eye}.
## `is_clear` (cell -> bool) says what light passes over.
func trace(is_clear: Callable) -> Dictionary:
	var points: Array[Vector2i] = [lamp]
	if mirrors.is_empty():
		return {"points": points, "hit": false}
	var at := lamp
	var going := heading(lamp, mirrors[0])
	for step in MAX_STEPS:
		if going == Vector2i.ZERO or not bool(is_clear.call(at + going)) or (blocker and blocker.crates.has(at + going)):
			break
		at += going
		if at == eye:
			points.append(at)
			return {"points": points, "hit": true}
		var i := mirrors.find(at)
		if i >= 0:
			points.append(at)
			going = bounce(turns[i], going)
	if points[-1] != at:
		points.append(at)
	return {"points": points, "hit": false}


## The first mirror along the way that isn't right yet, or -1.
func next_mirror() -> int:
	for i in answer.size():
		if turns[i] != answer[i]:
			return i
	return -1
