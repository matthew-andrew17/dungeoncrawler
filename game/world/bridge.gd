class_name Bridge
extends Node2D
## A plank bridge over a river (FloorPlan.bridges): a wooden deck over the bridge's floor cells,
## planks laid across the way you walk, a rail with posts along each side and a short abutment
## onto each bank. Drawn once on the floor-decal layer, so actors walk over it.

const WOOD := Color(0.42, 0.29, 0.17)
const WOOD_LIGHT := Color(0.55, 0.39, 0.23)
const WOOD_DARK := Color(0.24, 0.16, 0.09)
const RAIL_LIFT := 5.0
const ABUTMENT := 0.35  # cells onto each bank

var cells: Array[Vector2i] = []
var across := Vector2i(0, 1)
var map: ArenaMap


func setup(bridge: Dictionary, p_map: ArenaMap) -> Bridge:
	cells.assign(bridge.cells)
	across = bridge.across
	map = p_map
	name = "Bridge"
	return self


func _draw() -> void:
	if cells.is_empty() or map == null:
		return
	var lo := cells[0]
	var hi := cells[0]
	for c in cells:
		lo = Vector2i(mini(lo.x, c.x), mini(lo.y, c.y))
		hi = Vector2i(maxi(hi.x, c.x), maxi(hi.y, c.y))
	var origin := map.cell_to_world(Vector2i.ZERO)
	var ax := map.cell_to_world(Vector2i(1, 0)) - origin
	var ay := map.cell_to_world(Vector2i(0, 1)) - origin
	var at := func(gx: float, gy: float) -> Vector2:
		return origin + ax * gx + ay * gy
	# Grid-space deck rect, stretched onto the banks along `across`.
	var x0 := lo.x - 0.5
	var x1 := hi.x + 0.5
	var y0 := lo.y - 0.5
	var y1 := hi.y + 0.5
	if across.x != 0:
		x0 -= ABUTMENT
		x1 += ABUTMENT
	else:
		y0 -= ABUTMENT
		y1 += ABUTMENT
	var shadow := PackedVector2Array([at.call(x0, y0), at.call(x1, y0), at.call(x1, y1), at.call(x0, y1)])
	for i in shadow.size():
		shadow[i] += Vector2(0, 3)
	draw_colored_polygon(shadow, Color(0, 0, 0, 0.35))
	draw_colored_polygon(PackedVector2Array([at.call(x0, y0), at.call(x1, y0), at.call(x1, y1), at.call(x0, y1)]), WOOD)
	# Planks: seams across the way you walk, alternating tones.
	var length := (x1 - x0) if across.x != 0 else (y1 - y0)
	var planks := int(length / 0.25)
	for i in planks:
		var t0 := float(i) / planks
		var t1 := float(i + 1) / planks
		var quad: PackedVector2Array
		if across.x != 0:
			var a := lerpf(x0, x1, t0)
			var b := lerpf(x0, x1, t1)
			quad = PackedVector2Array([at.call(a, y0), at.call(b, y0), at.call(b, y1), at.call(a, y1)])
		else:
			var a := lerpf(y0, y1, t0)
			var b := lerpf(y0, y1, t1)
			quad = PackedVector2Array([at.call(x0, a), at.call(x1, a), at.call(x1, b), at.call(x0, b)])
		if i % 2 == 1:
			draw_colored_polygon(quad, WOOD_LIGHT)
		draw_line(quad[0], quad[3], WOOD_DARK, 1.0)
	# Rails along both sides, on posts.
	var lift := Vector2(0, -RAIL_LIFT)
	var sides: Array = []
	if across.x != 0:
		sides = [[at.call(x0, y0 + 0.1), at.call(x1, y0 + 0.1)], [at.call(x0, y1 - 0.1), at.call(x1, y1 - 0.1)]]
	else:
		sides = [[at.call(x0 + 0.1, y0), at.call(x0 + 0.1, y1)], [at.call(x1 - 0.1, y0), at.call(x1 - 0.1, y1)]]
	for side: Array in sides:
		var a: Vector2 = side[0]
		var b: Vector2 = side[1]
		var posts := maxi(2, roundi(length) + 1)
		for i in posts:
			var p := a.lerp(b, float(i) / (posts - 1))
			draw_line(p, p + lift, WOOD_DARK, 2.0)
		draw_line(a + lift, b + lift, WOOD_DARK, 2.0)
		draw_line(a + lift + Vector2(0, -1), b + lift + Vector2(0, -1), WOOD_LIGHT, 1.0)
