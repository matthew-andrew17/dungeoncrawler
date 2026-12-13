class_name Roof
extends Node2D
## The roof of a building on an outdoor floor (FloorPlan.buildings). It stands in the y-sorted world
## at the building's front corner, so whoever is behind the building is hidden by it like by a wall.
## While nobody is inside it is solid and the inside is sealed in the fog (FogOfWar.set_cells_sealed);
## when any player stands inside or in the doorway it fades out over ~0.25 s and the inside opens up,
## and it closes again when everyone has left (co-op: open while anyone is in).

const STYLES := {
	"slate": [Color(0.33, 0.36, 0.42), Color(0.24, 0.26, 0.31), Color(0.16, 0.17, 0.2)],
	"thatch": [Color(0.72, 0.6, 0.34), Color(0.56, 0.45, 0.24), Color(0.36, 0.28, 0.14)],
	"tin": [Color(0.62, 0.64, 0.6), Color(0.46, 0.48, 0.46), Color(0.3, 0.3, 0.3)],
}
const OPEN_ALPHA := 0.0
const FADE_RATE := 4.0
const RISE := 14.0

var map: ArenaMap
var inside: Rect2i
var door: Array[Vector2i] = []
var style := "slate"
var is_open := false
var _cells: Array[Vector2i] = []
var _eaves := PackedVector2Array()
var _apex := Vector2.ZERO


func setup(building: Dictionary, p_map: ArenaMap, p_style: String) -> Roof:
	map = p_map
	inside = building.rect
	door.assign(building.door)
	style = p_style if STYLES.has(p_style) else "slate"
	name = "Roof"
	for y in range(inside.position.y, inside.end.y):
		for x in range(inside.position.x, inside.end.x):
			_cells.append(Vector2i(x, y))
	# The footprint (wall ring) in world space: its four extreme diamond corners.
	var ring := inside.grow(1)
	var top := Vector2(0, INF)
	var bottom := Vector2(0, -INF)
	var left := Vector2(INF, 0)
	var right := Vector2(-INF, 0)
	var hx := ArenaTiles.TILE_SIZE.x * 0.5
	var hy := ArenaTiles.TILE_SIZE.y * 0.5
	for c: Vector2i in [ring.position, Vector2i(ring.end.x - 1, ring.position.y), ring.end - Vector2i.ONE, Vector2i(ring.position.x, ring.end.y - 1)]:
		var p := map.cell_to_world(c)
		for v: Vector2 in [p + Vector2(0, -hy), p + Vector2(hx, 0), p + Vector2(0, hy), p + Vector2(-hx, 0)]:
			if v.y < top.y: top = v
			if v.y > bottom.y: bottom = v
			if v.x < left.x: left = v
			if v.x > right.x: right = v
	position = bottom
	var lift := Vector2(0, -ArenaTiles.WALL_HEIGHT)
	var center := (top + bottom + left + right) * 0.25
	for v: Vector2 in [top, right, bottom, left]:
		_eaves.append(v + (v - center).normalized() * 3.0 + lift - position)
	_apex = center + lift + Vector2(0, -RISE) - position
	return self


func _ready() -> void:
	_set_sealed(true)


func _process(delta: float) -> void:
	var want := _anyone_inside()
	if want != is_open:
		is_open = want
		_set_sealed(not is_open)
	modulate.a = move_toward(modulate.a, OPEN_ALPHA if is_open else 1.0, FADE_RATE * delta)


func _anyone_inside() -> bool:
	for p in PlayerRegistry.get_players():
		var c := map.world_to_cell((p as Node2D).global_position)
		if inside.has_point(c) or door.has(c):
			return true
	return false


func _set_sealed(sealed: bool) -> void:
	var fog := get_tree().get_first_node_in_group("fog_of_war") as FogOfWar
	if fog:
		fog.set_cells_sealed(_cells, sealed)


func _draw() -> void:
	var shades: Array = STYLES[style]
	# Four hips to the apex: back faces first, then the two front faces (left lit, right shaded).
	var faces := [[0, 1, shades[1]], [3, 0, shades[0]], [2, 3, shades[0]], [1, 2, shades[2]]]
	for f: Array in faces:
		var a: Vector2 = _eaves[f[0]]
		var b: Vector2 = _eaves[f[1]]
		draw_colored_polygon(PackedVector2Array([a, b, _apex]), f[2])
	var line := (shades[2] as Color).darkened(0.4)
	# Courses of slates/thatch on the two front faces.
	for f: Array in [[2, 3], [1, 2]]:
		var a: Vector2 = _eaves[f[0]]
		var b: Vector2 = _eaves[f[1]]
		for i in range(1, 4):
			var t := i / 4.0
			draw_line(a.lerp(_apex, t), b.lerp(_apex, t), line.lightened(0.15), 1.0)
	for i in 4:
		draw_line(_eaves[i], _apex, line, 1.0)
	draw_polyline(PackedVector2Array([_eaves[3], _eaves[2], _eaves[1]]), line, 1.0)
