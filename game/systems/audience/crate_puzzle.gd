class_name CratePuzzle
extends RefCounted
## A `push` quest step (QuestLog): crates shoved one cell at a time onto their own floor plates (crate i
## belongs on pad i). Pure state and rules, unit tested; PushCrate and PushPlate are the scene half.
##
## Crates only move inside `area`: cells whose eight neighbours are all open floor. So a crate can always be
## walked round and pushed back the way it came, never seals a doorway, and the puzzle can't be spoiled.
##
## The thing standing in a `beam` step's light (BeamPuzzle.blocker) is one too, with no plate: anywhere off the
## light will do, and it can always be shoved back in.

const DIRS: Array[Vector2i] = [Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT, Vector2i.UP]
const SOLVE_LIMIT := 60

var crates: Array[Vector2i] = []
var pads: Array[Vector2i] = []
var area := {}
## Cells a crate only has to be clear of, when it has no plate of its own; its pad is just the nearest such spot.
var off := {}


static func create(p_crates: Array[Vector2i], p_pads: Array[Vector2i], p_area: Dictionary) -> CratePuzzle:
	var p := CratePuzzle.new()
	p.crates = p_crates.duplicate()
	p.pads = p_pads.duplicate()
	p.area = p_area
	return p


## One crate at `cell` that has to be shoved clear of `p_off` (the cells some light crosses).
static func create_blocker(cell: Vector2i, p_area: Dictionary, p_off: Array[Vector2i]) -> CratePuzzle:
	var p := create([cell] as Array[Vector2i], [cell] as Array[Vector2i], p_area)
	for c in p_off:
		p.off[c] = true
	var fewest := SOLVE_LIMIT
	for c: Vector2i in p_area:
		if p.off.has(c):
			continue
		var way := p.plan(0, c)
		if not way.is_empty() and way.size() < fewest:
			fewest = way.size()
			p.pads[0] = c
	return p


## The cells of `rect` a crate may stand on; `is_open` (cell -> bool) says what is clear floor.
static func area_in(rect: Rect2i, is_open: Callable) -> Dictionary:
	var out := {}
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var c := Vector2i(x, y)
			var clear := true
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					clear = clear and bool(is_open.call(c + Vector2i(dx, dy)))
			if clear:
				out[c] = true
	return out


## The ground a blocker at `cell` may be shoved about on: two cells each way, never up against the `pieces` (lamp,
## mirrors, target), so there's always room to stand at a mirror.
static func blocker_area(cell: Vector2i, pieces: Array, is_open: Callable) -> Dictionary:
	return area_in(Rect2i(cell, Vector2i.ONE).grow(2), func(c: Vector2i) -> bool:
		return bool(is_open.call(c)) and (c == cell or not pieces.has(c)))


## The smallest rectangle round some cells, `margin` cells wider on every side.
static func rect_round(cells: Array[Vector2i], margin: int) -> Rect2i:
	var rect := Rect2i(cells[0], Vector2i.ONE)
	for c in cells:
		rect = rect.merge(Rect2i(c, Vector2i.ONE))
	return rect.grow(margin)


func is_home(i: int) -> bool:
	return crates[i] == pads[i] if off.is_empty() else not off.has(crates[i])


func home_count() -> int:
	var n := 0
	for i in crates.size():
		n += 1 if is_home(i) else 0
	return n


func solved() -> bool:
	return home_count() == crates.size()


## Put every crate on its plate (a floor resumed after the step was done).
func finish() -> void:
	crates = pads.duplicate()


## Can crate `i` go one cell along `dir`? The pusher stands on the far side, so that has to be free too.
func can_push(i: int, dir: Vector2i) -> bool:
	return area.has(crates[i] + dir) and not crates.has(crates[i] + dir) and not crates.has(crates[i] - dir)


func push(i: int, dir: Vector2i) -> bool:
	if (solved() and off.is_empty()) or not can_push(i, dir):
		return false
	crates[i] += dir
	return true


## The fewest pushes that bring crate `i` to `goal` with the others where they are ([] when there's no way).
func plan(i: int, goal: Vector2i) -> Array[Vector2i]:
	var came := {crates[i]: Vector2i.ZERO}
	var frontier: Array[Vector2i] = [crates[i]]
	var head := 0
	while head < frontier.size() and not came.has(goal):
		var c := frontier[head]
		head += 1
		for d in DIRS:
			var to := c + d
			if came.has(to) or not area.has(to) or _is_other(i, to) or _is_other(i, c - d):
				continue
			came[to] = d
			frontier.append(to)
	var out: Array[Vector2i] = []
	if not came.has(goal):
		return out
	var at := goal
	while at != crates[i]:
		out.push_front(came[at])
		at -= came[at]
	return out


## Does following next_push from here solve it? Crates already home can wall another one off.
func solvable() -> bool:
	var p := create(crates, pads, area)
	p.off = off
	for n in SOLVE_LIMIT:
		if p.solved():
			return true
		var next := p.next_push()
		if next.is_empty():
			return false
		p.push(int(next.crate), next.dir)
	return p.solved()


func _is_other(i: int, cell: Vector2i) -> bool:
	var k := crates.find(cell)
	return k >= 0 and k != i


## What to push next: {crate, dir}, {} once solved. A crate in another's way is moved aside.
func next_push() -> Dictionary:
	for i in crates.size():
		if not is_home(i):
			var way := plan(i, pads[i])
			if not way.is_empty():
				return {"crate": i, "dir": way[0]}
	for i in crates.size():
		if is_home(i):
			continue
		for d in DIRS:
			if can_push(i, d) and not pads.has(crates[i] + d):
				return {"crate": i, "dir": d}
	return {}
