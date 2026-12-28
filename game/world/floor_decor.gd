class_name FloorDecor
extends Node2D
## Painted floor decoration per biome (BiomeDefinition.floor_decor), drawn on the FloorDecals layer
## under everything else: Hollowmere's rugs, the Cubicle Farm's evacuation arrows (which, unusually
## for signage, point at the exit), the Showroom's arrows (one continuous route to the exit: there is no
## other way out), the Ossuary's ledger stones, and the trodden paths outdoors. Purely visual.
##
## Placement is pure (place) and hashed from the floor seed and room index, so it never shifts an
## RNG stream and the same seed gives the same decoration.

const KINDS: Array[StringName] = [&"", &"rug", &"evac_arrows", &"tape_marks", &"route_arrows", &"slabs", &"gravel_path", &"dirt_path"]
## Share of eligible rooms that get a rug / arrows.
const RUG_CHANCE := 0.75
const ARROW_CHANCE := 0.8
const ARROW_LENGTH := 3

const RUG := Color("6e1f2e")
const RUG_DARK := Color("4e1522")
const RUG_LIGHT := Color("8a2a3c")
const GOLD := Color("c9a24a")
const GOLD_DARK := Color("8f6f2c")
const MAT := Color("5a6a8a")
const MAT_EDGE := Color("e8c22e")
const ARROW := Color(0.25, 0.62, 0.36, 0.85)
const ROUTE := Color(0.16, 0.29, 0.6, 0.75)
## One route arrow every so many cells.
const ROUTE_STEP := 6
const SLAB := Color("4a443d")
const SLAB_EDGE := Color("26211c")
const SLAB_MARK := Color("7a7060")
## Path kind -> [verge, surface, pebbles].
const PATHS := {
	&"gravel_path": [Color("3c3a2c"), Color("5a5446"), Color("7c7664")],
	&"dirt_path": [Color("35301f"), Color("4e3e2c"), Color("6a5840")],
}
const TAPES: Array[Color] = [Color("e8e4d8"), Color("f0c020")]

var items: Array[Dictionary] = []
var _origin := Vector2.ZERO


func setup(plan: FloorPlan, kind: StringName, map: ArenaMap) -> FloorDecor:
	name = "FloorDecor"
	items = place(plan, kind)
	_origin = map.cell_to_world(Vector2i.ZERO)
	return self


## The decoration for a floor: [{type: "rug" | "mat", rect: Rect2i} | {type: "arrow", from: Vector2i,
## dir: Vector2i, length: int} | {type: "tape", cell: Vector2i, color: int}].
static func place(plan: FloorPlan, kind: StringName) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if kind == &"":
		return out
	if kind == &"route_arrows":
		# The Showroom stands its room sets on display mats, off the marked route.
		for group in plan.arrangements:
			if _all_floor(plan, group.grow(1)):
				out.append({"type": "mat", "rect": group.grow(1)})
		out.append_array(_route_arrows(route(plan, plan.stairs_cell)))
		return out
	if PATHS.has(kind) and not plan.roads.is_empty():
		for road in plan.roads:
			out.append({"type": "path", "cells": road.points, "look": kind, "width": float(road.width)})
		return out
	if PATHS.has(kind):
		for to: Vector2i in [plan.stairs_cell] + plan.waypoints:
			var cells := route(plan, to)
			if cells.size() >= 3:
				out.append({"type": "path", "cells": cells, "look": kind})
		return out
	if kind == &"rug":
		# A rug goes under the furniture that was arranged on it; the rooms without any get a runner.
		for group in plan.arrangements:
			if _all_floor(plan, group.grow(1)):
				out.append({"type": "rug", "rect": group.grow(1)})
	for i in plan.rooms.size():
		var room: Dictionary = plan.rooms[i]
		if room.get("hidden", false) or i == plan.green_room or i == plan.guild_room:
			continue
		if plan.arrangements.any(func(g: Rect2i) -> bool: return g.intersects(room.rect)):
			continue
		var rect: Rect2i = room.rect
		var roll := _roll(plan, i, 0)
		match kind:
			&"rug":
				if roll < RUG_CHANCE:
					var rug := _fit_rug(plan, rect)
					if rug.size != Vector2i.ZERO:
						out.append({"type": "rug", "rect": rug})
			&"evac_arrows":
				if roll < ARROW_CHANCE and not rect.has_point(plan.stairs_cell):
					var from: Vector2i = room.get("center", rect.get_center())
					var to := plan.stairs_cell - from
					var dir := Vector2i(signi(to.x), 0) if absi(to.x) >= absi(to.y) else Vector2i(0, signi(to.y))
					var cells: Array[Vector2i] = []
					for k in ARROW_LENGTH:
						cells.append(from + dir * k)
					if dir != Vector2i.ZERO and cells.all(func(c: Vector2i) -> bool: return _is_floor(plan, c)):
						out.append({"type": "arrow", "from": from, "dir": dir, "length": ARROW_LENGTH})
			&"slabs":
				for k in 1 + int(roll * 3.0):
					var at := rect.position + Vector2i(
						int(_roll(plan, i, 1 + k) * rect.size.x), int(_roll(plan, i, 11 + k) * rect.size.y))
					var long := Vector2i(2, 1) if _roll(plan, i, 21 + k) < 0.5 else Vector2i(1, 2)
					var slab := Rect2i(at, long)
					if _all_floor(plan, slab) and not out.any(func(o: Dictionary) -> bool: return (o.rect as Rect2i).intersects(slab)):
						out.append({"type": "slab", "rect": slab})
			&"tape_marks":
				for k in 1 + int(roll * 2.0):
					var cell := rect.position + Vector2i(
						int(_roll(plan, i, 1 + k) * rect.size.x), int(_roll(plan, i, 11 + k) * rect.size.y))
					if _is_floor(plan, cell):
						out.append({"type": "tape", "cell": cell, "color": int(_roll(plan, i, 21 + k) * TAPES.size())})
	return out


## The walk from the start to `to`, keeping to open ground rather than hugging walls (empty if there is none).
static func route(plan: FloorPlan, to: Vector2i) -> Array[Vector2i]:
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0, 0, plan.width, plan.height)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for y in plan.height:
		for x in plan.width:
			var c := Vector2i(x, y)
			if not _is_floor(plan, c) and plan.rows[y][x] != ArenaLayout.DOOR:
				grid.set_point_solid(c)
				for n: Vector2i in [c + Vector2i.UP, c + Vector2i.DOWN, c + Vector2i.LEFT, c + Vector2i.RIGHT]:
					if grid.is_in_boundsv(n):
						grid.set_point_weight_scale(n, 3.0)
	for p in plan.props:
		if FloorPlan.SOLID_PROPS.has(p.kind):
			grid.set_point_solid(p.cell)
	grid.set_point_solid(to, false)
	grid.set_point_solid(plan.start_cell, false)
	return grid.get_id_path(plan.start_cell, to)


## Two-cell arrows laid along a route, each on a straight stretch and pointing the way the route goes.
static func _route_arrows(cells: Array[Vector2i]) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var next := 3
	for i in range(1, cells.size() - 2):
		if i < next:
			continue
		var dir := cells[i + 1] - cells[i]
		if absi(dir.x) + absi(dir.y) == 1 and cells[i + 2] - cells[i + 1] == dir:
			out.append({"type": "arrow", "from": cells[i], "dir": dir, "length": 2, "color": ROUTE})
			next = i + ROUTE_STEP
	return out


## A runner along the room's long axis: the middle third or so, one cell in from the walls.
static func _runner(rect: Rect2i) -> Rect2i:
	var inner := rect.grow(-1)
	if inner.size.x >= inner.size.y:
		var h := clampi(inner.size.y / 3 + 1, 2, 4)
		return Rect2i(inner.position.x, inner.position.y + (inner.size.y - h) / 2, inner.size.x, h)
	var w := clampi(inner.size.x / 3 + 1, 2, 4)
	return Rect2i(inner.position.x + (inner.size.x - w) / 2, inner.position.y, w, inner.size.y)


## The runner, or a narrower / shorter one that clears pillars; Rect2i() when none fits.
static func _fit_rug(plan: FloorPlan, rect: Rect2i) -> Rect2i:
	var rug := _runner(rect)
	var long_x := rug.size.x >= rug.size.y
	for narrow in 2:
		for trim in 4:
			var r := rug
			if long_x:
				r = r.grow_individual(-trim, 0, -trim, 0)
				if narrow and r.size.y > 2:
					r = r.grow_individual(0, -1, 0, 0) if r.size.y % 2 == 0 else r.grow_individual(0, -1, 0, -1)
			else:
				r = r.grow_individual(0, -trim, 0, -trim)
				if narrow and r.size.x > 2:
					r = r.grow_individual(-1, 0, 0, 0) if r.size.x % 2 == 0 else r.grow_individual(-1, 0, -1, 0)
			if r.size.x >= 2 and r.size.y >= 2 and maxi(r.size.x, r.size.y) >= 3 and _all_floor(plan, r):
				return r
	return Rect2i()


static func _all_floor(plan: FloorPlan, rect: Rect2i) -> bool:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if not _is_floor(plan, Vector2i(x, y)):
				return false
	return true


static func _is_floor(plan: FloorPlan, cell: Vector2i) -> bool:
	if cell.y < 0 or cell.y >= plan.rows.size() or cell.x < 0 or cell.x >= plan.rows[cell.y].length():
		return false
	return plan.rows[cell.y][cell.x] in [ArenaLayout.FLOOR, ArenaLayout.SPAWN]


static func _roll(plan: FloorPlan, room: int, salt: int) -> float:
	return float(absi(hash("decor:%d:%d:%d" % [plan.floor_seed, room, salt])) % 10000) / 10000.0


## Grid point (cell edges at +-0.5) to local position.
func _p(gx: float, gy: float) -> Vector2:
	return _origin + Vector2((gx - gy) * ArenaTiles.TILE_SIZE.x * 0.5, (gx + gy) * ArenaTiles.TILE_SIZE.y * 0.5)


func _quad(x0: float, y0: float, x1: float, y1: float) -> PackedVector2Array:
	return PackedVector2Array([_p(x0, y0), _p(x1, y0), _p(x1, y1), _p(x0, y1)])


func _draw() -> void:
	_draw_paths()
	for item in items:
		match item.type:
			"slab": _draw_slab(item.rect)
			"rug": _draw_rug(item.rect)
			"mat": _draw_mat(item.rect)
			"arrow": _draw_arrow(item.from, item.dir, item.length, item.get("color", ARROW))
			"tape": _draw_tape(item.cell, TAPES[item.color])


func _draw_rug(r: Rect2i) -> void:
	var x0 := r.position.x - 0.45
	var y0 := r.position.y - 0.45
	var x1 := r.end.x - 0.55
	var y1 := r.end.y - 0.55
	draw_colored_polygon(_quad(x0, y0, x1, y1), GOLD_DARK)
	draw_colored_polygon(_quad(x0 + 0.08, y0 + 0.08, x1 - 0.08, y1 - 0.08), GOLD)
	draw_colored_polygon(_quad(x0 + 0.2, y0 + 0.2, x1 - 0.2, y1 - 0.2), RUG)
	# A lattice of darker diamonds with a lighter heart, one per cell.
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var c := _p(x, y)
			var d := PackedVector2Array([c + Vector2(0, -5), c + Vector2(10, 0), c + Vector2(0, 5), c + Vector2(-10, 0)])
			draw_colored_polygon(d, RUG_DARK)
			draw_colored_polygon(PackedVector2Array([c + Vector2(0, -2), c + Vector2(4, 0), c + Vector2(0, 2), c + Vector2(-4, 0)]),
				RUG_LIGHT if (x + y) % 2 else GOLD_DARK)


## A display mat: plain carpet with a bright border, the edge of somebody's imaginary living room.
func _draw_mat(r: Rect2i) -> void:
	var x0 := r.position.x - 0.45
	var y0 := r.position.y - 0.45
	var x1 := r.end.x - 0.55
	var y1 := r.end.y - 0.55
	draw_colored_polygon(_quad(x0, y0, x1, y1), MAT_EDGE)
	draw_colored_polygon(_quad(x0 + 0.12, y0 + 0.12, x1 - 0.12, y1 - 0.12), MAT)


## Trodden paths: every route's verge first, then every surface, so crossing paths run into each other.
func _draw_paths() -> void:
	for layer in 3:
		for item in items:
			if item.type != "path":
				continue
			var colors: Array = PATHS[item.look]
			var line := PackedVector2Array()
			for c: Vector2i in item.cells:
				line.append(_p(c.x, c.y))
			for k in 2:
				line = _smoothed(line)
			# A drawn road has far-apart points and a width of its own.
			var wide := float(item.get("width", 0.0))
			if wide > 0.0:
				line = _spaced(line, 9.0)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
			for i in line.size():
				var at := Vector2(line[i].x, line[i].y * 2.0)
				var h := absi(hash("path:%d:%d" % [int(at.x), int(at.y)]))
				if layer < 2:
					FastDraw.disc(self, at, (15.0 if layer == 0 else 12.0) * (maxf(wide, 0.6) if wide > 0.0 else 1.0) + float(h % 4), colors[layer])
				elif h % 2 == 0:
					FastDraw.disc(self, at + Vector2(h / 7 % 19 - 9, h / 131 % 19 - 9) * maxf(1.0, wide), 1.5, colors[2])
			draw_set_transform(Vector2.ZERO)


## Points every `step` pixels along a line.
static func _spaced(line: PackedVector2Array, step: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var left := 0.0
	for i in line.size() - 1:
		var length := line[i].distance_to(line[i + 1])
		while left < length:
			out.append(line[i].lerp(line[i + 1], left / length))
			left += step
		left -= length
	return out


## One round of corner cutting (Chaikin), ends kept.
static func _smoothed(line: PackedVector2Array) -> PackedVector2Array:
	if line.size() < 3:
		return line
	var out := PackedVector2Array([line[0]])
	for i in line.size() - 1:
		out.append(line[i].lerp(line[i + 1], 0.25))
		out.append(line[i].lerp(line[i + 1], 0.75))
	out.append(line[line.size() - 1])
	return out


## A ledger stone set in the crypt floor, its name worn down to two lines.
func _draw_slab(r: Rect2i) -> void:
	var x0 := r.position.x - 0.4
	var y0 := r.position.y - 0.4
	var x1 := r.end.x - 0.6
	var y1 := r.end.y - 0.6
	draw_colored_polygon(_quad(x0, y0, x1, y1), SLAB_EDGE)
	draw_colored_polygon(_quad(x0 + 0.07, y0 + 0.07, x1 - 0.07, y1 - 0.07), SLAB)
	var c := Vector2(x0 + x1, y0 + y1) * 0.5
	if r.size.x > r.size.y:
		draw_line(_p(x0 + 0.3, c.y), _p(x1 - 0.3, c.y), SLAB_MARK, 1.0)
		draw_line(_p(x0 + 0.6, c.y - 0.2), _p(x0 + 0.6, c.y + 0.2), SLAB_MARK, 1.0)
	else:
		draw_line(_p(c.x, y0 + 0.3), _p(c.x, y1 - 0.3), SLAB_MARK, 1.0)
		draw_line(_p(c.x - 0.2, y0 + 0.6), _p(c.x + 0.2, y0 + 0.6), SLAB_MARK, 1.0)


func _draw_arrow(from: Vector2i, dir: Vector2i, length: int, color: Color = ARROW) -> void:
	var side := Vector2(-dir.y, dir.x) * 0.1
	var d := Vector2(dir)
	for k in length:
		var a := Vector2(from) + d * (k - 0.45)
		var b := Vector2(from) + d * (k + 0.3)
		if k == length - 1:
			b = Vector2(from) + d * (k + 0.05)
			var tip := Vector2(from) + d * (k + 0.6)
			var wide := side * 3.0
			draw_colored_polygon(PackedVector2Array([_p(a.x + side.x, a.y + side.y), _p(a.x - side.x, a.y - side.y),
				_p(b.x - wide.x, b.y - wide.y), _p(tip.x, tip.y), _p(b.x + wide.x, b.y + wide.y)]), color)
		else:
			draw_colored_polygon(PackedVector2Array([_p(a.x + side.x, a.y + side.y), _p(b.x + side.x, b.y + side.y),
				_p(b.x - side.x, b.y - side.y), _p(a.x - side.x, a.y - side.y)]), color)


func _draw_tape(cell: Vector2i, color: Color) -> void:
	var c := _p(cell.x, cell.y)
	draw_line(c + Vector2(-6, -3), c + Vector2(6, 3), color, 2.0)
	draw_line(c, c + Vector2(5, -2.5), color, 2.0)
