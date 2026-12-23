class_name PassageCheck
extends RefCounted
## Can a contestant's body really get everywhere the grid says it can? The grid calls a cell walkable or
## not; what stops a body is the smoothed wall outline and the pit edges, so a cell can be open on paper and
## too thin to squeeze through. Pure geometry over a built ArenaMap's collision (no physics space), so unit
## tests can run it on any floor or campaign map.

## A contestant's collision radius (PlayerCharacter.body_radius), in world pixels.
const BODY := 5.0
## Samples per cell side.
const STEPS := 8
const REACH := 1

var map: ArenaMap
var _origin := Vector2.ZERO
var _ax := Vector2.ZERO
var _ay := Vector2.ZERO
## Solid props standing on walkable cells (cell -> true) and how wide they are, when the caller gives any.
var _props := {}
var _prop_radius := 0.0
var _segments := {}  # Vector2i cell -> PackedVector2Array of world-space segment ends near it


func _init(p_map: ArenaMap, props: Array[Vector2i] = [], prop_radius := 0.0) -> void:
	map = p_map
	for c in props:
		_props[c] = true
	_prop_radius = prop_radius
	_origin = map.floor_layer.map_to_local(Vector2i.ZERO)
	_ax = map.floor_layer.map_to_local(Vector2i(1, 0)) - _origin
	_ay = map.floor_layer.map_to_local(Vector2i(0, 1)) - _origin
	for loop in map.collision_outline.loops:
		for i in loop.size():
			_add(loop[i], loop[(i + 1) % loop.size()])
	for y in map.layout.height:
		for x in map.layout.width:
			if map.layout.is_pit(Vector2i(x, y)):
				var sq := WallOutline.square(Vector2i(x, y))
				for i in 4:
					_add(sq[i], sq[(i + 1) % 4])


## Pairs of side-by-side walkable cells [a, b] that a body can't get between, going no further round than the
## cells touching them. With `among`, only pairs with one of those cells in them.
func blocked_pairs(among: Array[Vector2i] = []) -> Array[Array]:
	var wanted := {}
	for c in among:
		wanted[c] = true
	var out: Array[Array] = []
	for cell in map.layout.walkable_cells():
		if _props.has(cell):
			continue
		for d: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
			if not wanted.is_empty() and not wanted.has(cell) and not wanted.has(cell + d):
				continue
			if map.layout.is_walkable(cell + d) and not _props.has(cell + d) and not can_pass(cell, cell + d):
				out.append([cell, cell + d])
	return out


func can_pass(a: Vector2i, b: Vector2i) -> bool:
	var straight := true
	for i in STEPS + 1:
		if not _fits(Vector2(a).lerp(Vector2(b), float(i) / STEPS)):
			straight = false
			break
	return straight or _way_round(a, b)


func _way_round(a: Vector2i, b: Vector2i) -> bool:
	var area := Rect2i(a, Vector2i.ONE).merge(Rect2i(b, Vector2i.ONE)).grow(REACH)
	var lo := area.position * STEPS
	var hi := area.end * STEPS
	var seen := {}
	var stack: Array[Vector2i] = []
	for y in range(a.y * STEPS, (a.y + 1) * STEPS):
		for x in range(a.x * STEPS, (a.x + 1) * STEPS):
			if _fits(_sample(Vector2i(x, y))):
				stack.append(Vector2i(x, y))
				seen[Vector2i(x, y)] = true
	while not stack.is_empty():
		var s: Vector2i = stack.pop_back()
		if Vector2i(floori(float(s.x) / STEPS), floori(float(s.y) / STEPS)) == b:
			return true
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := s + d
			if n.x < lo.x or n.y < lo.y or n.x >= hi.x or n.y >= hi.y or seen.has(n):
				continue
			seen[n] = true
			if _fits(_sample(n)):
				stack.append(n)
	return false


## The grid point of a sample: cell c covers [c - 0.5, c + 0.5].
static func _sample(s: Vector2i) -> Vector2:
	return (Vector2(s) + Vector2(0.5, 0.5)) / STEPS - Vector2(0.5, 0.5)


func _fits(g: Vector2) -> bool:
	var cell := WallOutline.cell_of(g)
	if map.layout.is_pit(cell) or not map.collision_outline.is_open_at(g):
		return false
	var p := _world(g)
	if not _props.is_empty():
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var c := cell + Vector2i(dx, dy)
				if _props.has(c) and _world(Vector2(c)).distance_to(p) < BODY + _prop_radius:
					return false
	if not _segments.has(cell):
		return true
	var near: PackedVector2Array = _segments[cell]
	for i in range(0, near.size(), 2):
		if Geometry2D.get_closest_point_to_segment(p, near[i], near[i + 1]).distance_squared_to(p) < BODY * BODY:
			return false
	return true


func _world(g: Vector2) -> Vector2:
	return _origin + _ax * g.x + _ay * g.y


## Files a segment (grid units) under every cell a body touching it could stand in.
func _add(a: Vector2, b: Vector2) -> void:
	var lo := WallOutline.cell_of(a.min(b)) - Vector2i.ONE
	var hi := WallOutline.cell_of(a.max(b)) + Vector2i.ONE
	for y in range(lo.y, hi.y + 1):
		for x in range(lo.x, hi.x + 1):
			var c := Vector2i(x, y)
			if not _segments.has(c):
				_segments[c] = PackedVector2Array()
			var list: PackedVector2Array = _segments[c]
			list.append(_world(a))
			list.append(_world(b))
			_segments[c] = list
