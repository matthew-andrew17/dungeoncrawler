class_name ChannelRim
extends Node2D
## The edges of a sunken channel (BiomeDefinition.sunken_channels): a pale stone kerb all round every pit, and
## on the two far sides, where you can see it, the brick going down to the sludge with a scum line at the
## bottom. It says plainly where the walkway stops. Drawn once, on the floor.

const DEPTH := 6.0
const KERB := Color("8c989e")
const KERB_LOW := Color("5c686e")
const BRICK_LEFT := Color("4a3c34")
const BRICK_RIGHT := Color("5e4c40")
const JOINT := Color("2e2622")
const SCUM := Color("7fa63c")
const SLUDGE := Color("35521c")
const SLUDGE_HI := Color("6fae3a")
const UNDER_BRIDGE := Color("120e0a")

var _plan: FloorPlan
var _map: ArenaMap


func setup(plan: FloorPlan, map: ArenaMap) -> ChannelRim:
	_plan = plan
	_map = map
	name = "ChannelRim"
	return self


func _draw() -> void:
	var half := Vector2(ArenaTiles.TILE_SIZE) * 0.5
	var decks := {}
	for b: Dictionary in _plan.bridges:
		for c: Vector2i in b.cells:
			decks[c] = true
	var pouring := {}
	for r: Dictionary in _plan.rivers:
		for run in Outfall.mouths(r, _map.layout):
			for c: Vector2i in run:
				pouring[c] = r.flow
	var down := Vector2(0, DEPTH)
	for y in _plan.height:
		for x in _plan.width:
			var c := Vector2i(x, y)
			if not _map.layout.is_pit(c):
				continue
			var at := _map.cell_to_world(c)
			var top := at + Vector2(0, -half.y)
			var right := at + Vector2(half.x, 0)
			var left := at + Vector2(-half.x, 0)
			var bottom := at + Vector2(0, half.y)
			for back: Array in [[Vector2i.UP, top, right, BRICK_LEFT], [Vector2i.LEFT, left, top, BRICK_RIGHT]]:
				var beyond: Vector2i = c + (back[0] as Vector2i)
				if _map.layout.is_pit(beyond):
					continue
				var a: Vector2 = back[1]
				var b: Vector2 = back[2]
				var brick: Color = back[3]
				if decks.has(beyond):
					brick = UNDER_BRIDGE
				elif pouring.get(c, Vector2i.ZERO) == -(back[0] as Vector2i):
					brick = SLUDGE
				draw_colored_polygon(PackedVector2Array([a, b, b + down, a + down]), brick)
				if brick == SLUDGE:
					for i in 4:
						var p := a.lerp(b, (i + 0.5) / 4.0)
						draw_line(p, p + down, SLUDGE_HI, 1.0)
				elif brick != UNDER_BRIDGE:
					draw_line(a + down * 0.5, b + down * 0.5, JOINT, 1.0)
					for i in 4:
						var p := a.lerp(b, (i + 0.25) / 4.0)
						draw_line(p, p + down * 0.5, JOINT, 1.0)
						p = a.lerp(b, (i + 0.75) / 4.0)
						draw_line(p + down * 0.5, p + down, JOINT, 1.0)
				draw_line(a + down, b + down, SCUM if brick != UNDER_BRIDGE else BRICK_LEFT, 1.0)
				if _map.layout.is_walkable(beyond) and not decks.has(beyond):
					draw_line(a + Vector2(0, -1), b + Vector2(0, -1), KERB, 2.0)
			for front: Array in [[Vector2i.RIGHT, right, bottom], [Vector2i.DOWN, bottom, left]]:
				var beyond: Vector2i = c + (front[0] as Vector2i)
				if _map.layout.is_walkable(beyond) and not decks.has(beyond):
					draw_line((front[1] as Vector2) + Vector2(0, 1), (front[2] as Vector2) + Vector2(0, 1), KERB, 2.0)
					draw_line((front[1] as Vector2) + Vector2(0, 3), (front[2] as Vector2) + Vector2(0, 3), KERB_LOW, 1.0)
