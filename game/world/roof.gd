class_name Roof
extends Node2D
## The roof of a building on an outdoor floor (FloorPlan.buildings). It stands in the y-sorted world
## in upright strips (StandingStrips) along its two front walls, so whoever is behind the building is hidden by it
## like by a wall, and whoever stands beside it isn't covered by its windows and eaves.
## While nobody is inside it is solid and hides whatever is under it; when any player stands inside or in
## the doorway it fades out over ~0.25 s, and it closes again when everyone has left (co-op: open while
## anyone is in). The inside isn't sealed in the fog: the fog draws above the roof and would black it out.

const STYLES := {
	"slate": [Color(0.33, 0.36, 0.42), Color(0.24, 0.26, 0.31), Color(0.16, 0.17, 0.2)],
	"thatch": [Color(0.72, 0.6, 0.34), Color(0.56, 0.45, 0.24), Color(0.36, 0.28, 0.14)],
	"city": [Color(0.33, 0.36, 0.45), Color(0.24, 0.26, 0.34), Color(0.16, 0.17, 0.22)],
	"tin": [Color(0.62, 0.64, 0.6), Color(0.46, 0.48, 0.46), Color(0.3, 0.3, 0.3)],
}
## Painted roof tiles (art/roof_art.py), repeated along each face.
const TEXTURES := {
	"slate": preload("res://assets/tiles/roof_slate.png"),
	"thatch": preload("res://assets/tiles/roof_thatch.png"),
	"city": preload("res://assets/tiles/roof_city.png"),
	"tin": preload("res://assets/tiles/roof_tin.png"),
}
const OPEN_ALPHA := 0.0
const FADE_RATE := 4.0
## Roof pitch: pixels of rise per cell in from the eave; overhang past the walls, in cells.
const RISE_PER_CELL := 11.0
const OVERHANG := 0.2
## Texture repeats per cell of ground (4 courses a tile).
const COURSE_SCALE := 1.0
## Face brightness by the way it faces (grid direction): lit from the left of the screen.
const LIGHT := {Vector2(0, 1): 1.0, Vector2(1, 0): 0.62, Vector2(0, -1): 0.78, Vector2(-1, 0): 0.9}

var map: ArenaMap
var inside: Rect2i
var door: Array[Vector2i] = []
var style := "slate"
var is_open := false
var _cells: Array[Vector2i] = []
## The roof in grid space (cells; x, y on the ground and z in pixels up), projected through the same
## isometric mapping as the floor, so its courses foreshorten like the tiles below.
var _origin := Vector2.ZERO
var _ex := Vector2.ZERO
var _ey := Vector2.ZERO
## Eave corners (north, east, south, west of the footprint, grid units) and the ridge's two ends.
var _corners: Array[Vector2] = []
var _ridge: Array[Vector2] = []
var _eave_z := 0.0
var _ridge_z := 0.0
## Faces: [grid points, z per point, outward direction (grid), light].
var _faces: Array = []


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
	_origin = map.cell_to_world(Vector2i.ZERO)
	_ex = map.cell_to_world(Vector2i(1, 0)) - _origin
	_ey = map.cell_to_world(Vector2i(0, 1)) - _origin
	# A hip roof over the wall ring, overhanging it a little: the ridge runs along the long side.
	var ring := inside.grow(1)
	var lo := Vector2(ring.position) - Vector2(0.5 + OVERHANG, 0.5 + OVERHANG)
	var hi := Vector2(ring.end) - Vector2(0.5 - OVERHANG, 0.5 - OVERHANG)
	_corners = [lo, Vector2(hi.x, lo.y), hi, Vector2(lo.x, hi.y)]
	var w := hi.x - lo.x
	var h := hi.y - lo.y
	var c := (lo + hi) * 0.5
	_eave_z = ArenaTiles.WALL_HEIGHT
	_ridge_z = _eave_z + minf(w, h) * 0.5 * RISE_PER_CELL
	if w >= h:
		_ridge = [c - Vector2((w - h) * 0.5, 0), c + Vector2((w - h) * 0.5, 0)]
		_faces = [
			[[_corners[0], _corners[1], _ridge[1], _ridge[0]], Vector2(0, -1)],
			[[_corners[1], _corners[2], _ridge[1]], Vector2(1, 0)],
			[[_corners[2], _corners[3], _ridge[0], _ridge[1]], Vector2(0, 1)],
			[[_corners[3], _corners[0], _ridge[0]], Vector2(-1, 0)]]
	else:
		_ridge = [c - Vector2(0, (h - w) * 0.5), c + Vector2(0, (h - w) * 0.5)]
		_faces = [
			[[_corners[0], _corners[1], _ridge[0]], Vector2(0, -1)],
			[[_corners[1], _corners[2], _ridge[1], _ridge[0]], Vector2(1, 0)],
			[[_corners[2], _corners[3], _ridge[1]], Vector2(0, 1)],
			[[_corners[3], _corners[0], _ridge[0], _ridge[1]], Vector2(-1, 0)]]
	position = _to_screen(_corners[2], 0.0)
	y_sort_enabled = true
	var trim := Vector2.ONE * OVERHANG
	var west := _to_screen(_corners[3] + Vector2(trim.x, -trim.y), 0.0)
	var south := _to_screen(_corners[2] - trim, 0.0)
	var east := _to_screen(_corners[1] + Vector2(-trim.x, trim.y), 0.0)
	var ground := func(x: float) -> float:
		if x <= south.x:
			return lerpf(west.y, south.y, clampf((x - west.x) / (south.x - west.x), 0.0, 1.0))
		return lerpf(south.y, east.y, clampf((x - south.x) / (east.x - south.x), 0.0, 1.0))
	add_child(StandingStrips.new().setup(west.x - StandingStrips.WIDTH, east.x + StandingStrips.WIDTH, ground, _paint))
	return self


## Grid point at height z (pixels) to this node's local space.
func _to_screen(g: Vector2, z: float) -> Vector2:
	return _origin + _ex * g.x + _ey * g.y - Vector2(0, z) - position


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


## A shut cottage (no way in): a front door on one wall you can see, windows either side and on the other wall.
func _draw_front(on: StandingStrips.Strip) -> void:
	var h := _eave_z
	for wall: Array in [[_corners[3], _corners[2], 1.0], [_corners[1], _corners[2], 0.72]]:
		var from: Vector2 = wall[0]
		var to: Vector2 = wall[1]
		var trim := Vector2.ONE * OVERHANG
		from = from.clamp(_corners[0] + trim, _corners[2] - trim)
		to = to.clamp(_corners[0] + trim, _corners[2] - trim)
		var lit: float = wall[2]
		var door_here: bool = lit >= 1.0
		var cells := from.distance_to(to)
		var spots: Array[float] = [0.2, 0.8]
		if door_here:
			_panel(on, from, to, 0.5, 0.42 / cells, 0.0, h * 0.72, Color("6a3a26") * Color(lit, lit, lit))
			_panel(on, from, to, 0.5 + 0.22 / cells, 0.06 / cells, h * 0.3, h * 0.38, Color("d8b040"))
		else:
			spots = [0.3, 0.7]
		for at in spots:
			_panel(on, from, to, at, 0.44 / cells, h * 0.32, h * 0.72, Color("e8e0cc") * Color(lit, lit, lit))
			_panel(on, from, to, at, 0.3 / cells, h * 0.38, h * 0.66, Color("f2c864") if at < 0.5 else Color("2e3a4a"))


## A flat rectangle on a wall between two grid points: centred at `at` (0..1), `half` wide, from z0 to z1.
func _panel(on: StandingStrips.Strip, from: Vector2, to: Vector2, at: float, half: float, z0: float, z1: float, color: Color) -> void:
	var a := from.lerp(to, at - half)
	var b := from.lerp(to, at + half)
	StandingStrips.draw_shape(on, PackedVector2Array([_to_screen(a, z0), _to_screen(b, z0), _to_screen(b, z1), _to_screen(a, z1)]), Color(color, 1.0))


## The whole building's picture, as far as one strip shows it.
func _paint(on: StandingStrips.Strip) -> void:
	if door.is_empty():
		_draw_front(on)
	var shades: Array = STYLES[style]
	var tex: Texture2D = TEXTURES[style]
	# The eaves' shadow on the two front walls.
	var shadow := PackedVector2Array()
	for i: int in [1, 2, 3]:
		shadow.append(_to_screen(_corners[i], _eave_z))
	for i: int in [3, 2, 1]:
		shadow.append(_to_screen(_corners[i], _eave_z - 6.0))
	StandingStrips.draw_shape(on, shadow, Color(0, 0, 0, 0.35))
	# Back faces (facing away from the camera: -x, -y) first, then the front ones; lit from the left.
	var order := [0, 3, 1, 2]
	for i: int in order:
		_face(on, _faces[i][0], _faces[i][1], tex)
	var ridge_col := (shades[2] as Color).darkened(0.35)
	var hip_col := (shades[0] as Color).lightened(0.15)
	var r0 := _to_screen(_ridge[0], _ridge_z)
	var r1 := _to_screen(_ridge[1], _ridge_z)
	for i in 4:
		var near := _ridge[0] if _corners[i].distance_to(_ridge[0]) < _corners[i].distance_to(_ridge[1]) else _ridge[1]
		var top := _to_screen(near, _ridge_z)
		var foot := _to_screen(_corners[i], _eave_z)
		StandingStrips.draw_stroke(on, foot, top, ridge_col, 2.0)
		StandingStrips.draw_stroke(on, foot, top, hip_col, 1.0)
	StandingStrips.draw_stroke(on, r0, r1, ridge_col, 2.0)
	StandingStrips.draw_stroke(on, r0 + Vector2(0, -1), r1 + Vector2(0, -1), hip_col, 1.0)
	var eave := PackedVector2Array()
	for i: int in [1, 2, 3]:
		eave.append(_to_screen(_corners[i], _eave_z))
	for i in eave.size() - 1:
		StandingStrips.draw_stroke(on, eave[i], eave[i + 1], ridge_col, 1.0)
	_chimney(on)


## One face in grid space: points at the eave (first two) sit at eave height, the rest on the ridge.
## UVs are ground distances in cells: u along the eave, v in from the eave toward the ridge, so the
## courses run parallel to the eave and shrink with the same projection as the floor.
func _face(on: StandingStrips.Strip, pts: Array, outward: Vector2, tex: Texture2D) -> void:
	var a: Vector2 = pts[0]
	var b: Vector2 = pts[1]
	var e := (b - a).normalized()
	var screen := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in pts.size():
		var g: Vector2 = pts[i]
		screen.append(_to_screen(g, _eave_z if i < 2 else _ridge_z))
		uvs.append(Vector2((g - a).dot(e), -(g - a).dot(-outward)) * COURSE_SCALE)
	var light: float = LIGHT.get(outward, 0.8)
	var col := Color(light, light, light)
	StandingStrips.draw_shape(on, screen, col, uvs, tex)


## Slate and thatch roofs get a brick chimney standing on the back slope near the ridge; tin a stove pipe.
func _chimney(on: StandingStrips.Strip) -> void:
	var g := _ridge[1] + Vector2(0, -0.35)
	var z := _ridge_z - 0.35 * RISE_PER_CELL
	var base := _to_screen(g, z)
	if style == "tin":
		StandingStrips.draw_shape(on, _box(base + Vector2(-1.5, -9), Vector2(3, 9)), Color(0.35, 0.36, 0.36))
		StandingStrips.draw_shape(on, _box(base + Vector2(-2.5, -10), Vector2(5, 2)), Color(0.25, 0.25, 0.25))
		return
	var brick := Color(0.55, 0.3, 0.22)
	var hx := _ex * 0.22
	var hy := _ey * 0.22
	var up := Vector2(0, -10)
	# A small box: its left (+y) and right (+x) faces and its top, in the same projection.
	StandingStrips.draw_shape(on, PackedVector2Array([base - hx + hy, base + hx + hy, base + hx + hy + up, base - hx + hy + up]), brick)
	StandingStrips.draw_shape(on, PackedVector2Array([base + hx - hy, base + hx + hy, base + hx + hy + up, base + hx - hy + up]), brick.darkened(0.3))
	StandingStrips.draw_shape(on, PackedVector2Array([base - hx - hy + up, base + hx - hy + up, base + hx + hy + up, base - hx + hy + up]), Color(0.2, 0.16, 0.14))
	StandingStrips.draw_stroke(on, base - hx + hy + up * 0.5, base + hx + hy + up * 0.5, brick.darkened(0.45), 1.0)


static func _box(at: Vector2, size: Vector2) -> PackedVector2Array:
	return PackedVector2Array([at, at + Vector2(size.x, 0), at + size, at + Vector2(0, size.y)])
