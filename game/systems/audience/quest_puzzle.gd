class_name QuestPuzzle
extends RefCounted
## The state of one puzzle quest step (QuestLog `sequence` / `timed`), pure so it's unit tested. The scene
## half is PuzzleBoard (its parts on the floor).
##
## sequence: parts must be worked in order (0, 1, 2...); a wrong one resets the lot.
## timed: every part must be stepped on within `time` seconds of the first; the clock running out resets.

enum Result { NOTHING, PROGRESS, SOLVED, RESET }

var kind := "sequence"
var count := 2
var time_limit := 10.0
## Parts done so far (sequence: in order; timed: any order).
var lit: Array[int] = []
var solved := false
var _clock := 0.0


static func from_step(step: Dictionary) -> QuestPuzzle:
	var p := QuestPuzzle.new()
	p.kind = str(step.get("kind", "sequence"))
	p.count = maxi(2, (step.get("parts", []) as Array).size())
	p.time_limit = float(step.get("time", 10.0))
	return p


func is_lit(i: int) -> bool:
	return solved or lit.has(i)


## The part a player should work next (sequence: the next in order; timed: the first not yet lit), or -1.
func next_part() -> int:
	if solved:
		return -1
	if kind == "sequence":
		return lit.size()
	for i in count:
		if not lit.has(i):
			return i
	return -1


## Seconds left on a timed puzzle's clock (0 when it isn't running).
func time_left() -> float:
	return maxf(0.0, time_limit - _clock) if kind == "timed" and not lit.is_empty() and not solved else 0.0


## Part `i` was worked (Interact on a sequence part, stepped on for a timed plate).
func press(i: int) -> Result:
	if solved or i < 0 or i >= count or lit.has(i):
		return Result.NOTHING
	if kind == "sequence" and i != lit.size():
		var had := not lit.is_empty()
		lit.clear()
		return Result.RESET if had or i != 0 else Result.NOTHING
	if lit.is_empty():
		_clock = 0.0
	lit.append(i)
	if lit.size() >= count:
		solved = true
		return Result.SOLVED
	return Result.PROGRESS


## Time passes (timed puzzles only): RESET when the clock runs out with plates still to go.
func tick(delta: float) -> Result:
	if kind != "timed" or solved or lit.is_empty():
		return Result.NOTHING
	_clock += delta
	if _clock >= time_limit:
		lit.clear()
		return Result.RESET
	return Result.NOTHING
