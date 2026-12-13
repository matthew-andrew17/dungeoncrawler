class_name Roof
extends Node2D
## The roof of a building on an outdoor floor (FloorPlan.buildings). It stands in the y-sorted world
## at the building's front corner, so whoever is behind the building is hidden by it like by a wall.
## While nobody is inside it is solid and hides whatever is under it; when any player stands inside or in
## the doorway it fades out over ~0.25 s, and it closes again when everyone has left (co-op: open while
## anyone is in). The inside isn't sealed in the fog: the fog draws above the roof and would black it out.

const STYLES := {
	"slate": [Color(0.33, 0.36, 0.42), Color(0.24, 0.26, 0.31), Color(0.16, 0.17, 0.2)],
	"thatch": [Color(0.72, 0.6, 0.34), Color(0.56, 0.45, 0.24), Color(0.36, 0.28, 0.14)],
	"tin": [Color(0.62, 0.64, 0.6), Color(0.46, 0.48, 0.46), Color(0.3, 0.3, 0.3)],
}
## Painted roof tiles (art/roof_art.py), repeated along each face.
const TEXTURES := {
	"slate": preload("res://assets/tiles/roof_slate.png"),
	"thatch": preload("res://assets/tiles/roof_thatch.png"),
	"tin": preload("res://assets/tiles/roof_tin.png"),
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
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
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


func _process(delta: float) -> void:
	var want := _anyone_inside()
	if want != is_open:
		is_open = want
	modulate.a = move_toward(modulate.a, OPEN_ALPHA if is_open else 1.0, FADE_RATE * delta)


func _anyone_inside() -> bool:
	for p in PlayerRegistry.get_players():
		var c := map.world_to_cell((p as Node2D).global_position)
		if inside.has_point(c) or door.has(c):
			return true
	return false


func _draw() -> void:
	var shades: Array = STYLES[style]
	var tex: Texture2D = TEXTURES[style]
	# The eaves' shadow on the walls below the two front faces.
	var drop := Vector2(0, 5)
	draw_colored_polygon(PackedVector2Array([_eaves[3], _eaves[2], _eaves[1], _eaves[1] + drop, _eaves[2] + drop,
		_eaves[3] + drop]), Color(0, 0, 0, 0.35))
	# Four hips to the apex, painted (art/roof_art.py) with the courses along each eave: back faces
	# first, then the two front faces (lit from the left).
	for f: Array in [[0, 1, 0.8], [3, 0, 0.95], [2, 3, 1.0], [1, 2, 0.62]]:
		_face(_eaves[f[0]], _eaves[f[1]], tex, float(f[2]))
	var ridge := (shades[2] as Color).darkened(0.35)
	for i in 4:
		draw_line(_eaves[i], _apex, ridge, 2.0)
		draw_line(_eaves[i], _apex, (shades[0] as Color).lightened(0.2), 1.0)
	draw_polyline(PackedVector2Array([_eaves[3], _eaves[2], _eaves[1]]), ridge, 1.0)
	_chimney()


## One hip face, textured so the courses run parallel to its eave (u along the eave, v up the slope).
func _face(a: Vector2, b: Vector2, tex: Texture2D, light: float) -> void:
	var e := (b - a).normalized()
	var n := Vector2(e.y, -e.x)
	if n.dot(_apex - a) < 0.0:
		n = -n
	var pts := PackedVector2Array([a, b, _apex])
	var uvs := PackedVector2Array()
	var size := float(tex.get_width())
	for p in pts:
		uvs.append(Vector2((p - a).dot(e) / size, -(p - a).dot(n) / size))
	var c := Color(light, light, light)
	draw_polygon(pts, PackedColorArray([c, c, c]), uvs, tex)


## Slate and thatch roofs get a brick chimney on the back-right hip; tin sheds a stove pipe.
func _chimney() -> void:
	var base := _apex.lerp(_eaves[1], 0.35)
	if style == "tin":
		draw_rect(Rect2(base + Vector2(-1.5, -9), Vector2(3, 9)), Color(0.35, 0.36, 0.36))
		draw_rect(Rect2(base + Vector2(-2.5, -10), Vector2(5, 2)), Color(0.25, 0.25, 0.25))
		return
	var brick := Color(0.55, 0.3, 0.22)
	draw_colored_polygon(PackedVector2Array([base + Vector2(-4, -11), base + Vector2(0, -13), base + Vector2(0, 0), base + Vector2(-4, 2)]), brick)
	draw_colored_polygon(PackedVector2Array([base + Vector2(0, -13), base + Vector2(4, -11), base + Vector2(4, 2), base + Vector2(0, 0)]), brick.darkened(0.3))
	draw_colored_polygon(PackedVector2Array([base + Vector2(-4, -11), base + Vector2(0, -13), base + Vector2(4, -11), base + Vector2(0, -9)]), Color(0.2, 0.16, 0.14))
	for y: float in [-8.0, -4.0]:
		draw_line(base + Vector2(-4, y + 2), base + Vector2(0, y), brick.darkened(0.45), 1.0)
		draw_line(base + Vector2(0, y), base + Vector2(4, y + 2), brick.darkened(0.6), 1.0)
