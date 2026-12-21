class_name BossGate
extends Node2D
## A portcullis in one corridor mouth of the boss arena (FloorPlan.boss_gates). Raised, it's just a
## frame; BossArena drops it when the fight starts (solid for everyone, projectiles too) and lifts it
## when the boss falls. It never blocks sight: the bars are there to be seen through.
## Matt (Steam Deck playtest): the way in must read from across the room, so the frame is a heavy iron-bound
## stone arch with a skull plaque, braziers burning on both posts (LightMap lights the gate too), a red
## threshold on the floor and the portcullis's teeth showing under the lintel while it's raised.

const HEIGHT := 28.0
const BAR_STEP := 4.0
const DROP_SPEED := 7.0
const LIFT_SPEED := 2.0
const COLOR_BAR := Color("6b6f78")
const COLOR_BAR_DARK := Color("3a3d44")
const COLOR_FRAME := Color("2b2d33")
const COLOR_SEALED := Color(1.0, 0.35, 0.25, 0.85)
const COLOR_STONE := Color("8a8478")
const COLOR_STONE_DARK := Color("4e4a43")
const COLOR_IRON := Color("2a2b30")
const COLOR_PLAQUE := Color("c9a646")
const COLOR_THRESHOLD := Color(0.75, 0.12, 0.1, 0.55)
const POST_WIDTH := 7.0
const ARCH_RISE := 7.0
## Brazier flames flicker at this many redraws a second (cheap: a handful of gates per floor).
const FLICKER_RATE := 8.0

var cells: Array[Vector2i] = []
var map: ArenaMap
var closed := false
var _drop := 0.0
var _body: StaticBody2D
var _a := Vector2.ZERO
var _b := Vector2.ZERO
var _flicker := 0.0
var _frame := 0
## Why the gate is down before the fight (BossArena: the floor's quest isn't done), over the arch.
var _note: WorldPrompt


func setup(p_cells: Array, p_map: ArenaMap) -> BossGate:
	map = p_map
	var sum := Vector2.ZERO
	for c: Vector2i in p_cells:
		cells.append(c)
		sum += map.cell_to_world(c)
	position = sum / cells.size()
	name = "BossGate_%d_%d" % [cells[0].x, cells[0].y]
	# The gate spans the run of cells: half a cell past each end, along the run's grid axis.
	var axis := Vector2i(1, 0) if cells.size() < 2 or cells[0].y == cells[1].y else Vector2i(0, 1)
	var first := cells[0]
	var last := cells[0]
	for c in cells:
		if c.x + c.y < first.x + first.y:
			first = c
		if c.x + c.y > last.x + last.y:
			last = c
	var step := map.cell_to_world(axis) - map.cell_to_world(Vector2i.ZERO)
	_a = map.cell_to_world(first) - step * 0.5 - position
	_b = map.cell_to_world(last) + step * 0.5 - position
	return self


func _ready() -> void:
	add_to_group("boss_gates")
	_body = StaticBody2D.new()
	_body.collision_layer = 0
	_body.collision_mask = 0
	var hx := ArenaTiles.TILE_SIZE.x * 0.5
	var hy := ArenaTiles.TILE_SIZE.y * 0.5
	for c in cells:
		var p := map.cell_to_world(c) - position
		var poly := CollisionPolygon2D.new()
		poly.polygon = PackedVector2Array([p + Vector2(0, -hy), p + Vector2(hx, 0), p + Vector2(0, hy), p + Vector2(-hx, 0)])
		_body.add_child(poly)
	add_child(_body)
	_note = WorldPrompt.new()
	_note.position = Vector2(0, -HEIGHT - ARCH_RISE - 14.0)
	_note.color = Color(1.0, 0.85, 0.4)
	add_child(_note)
	set_physics_process(false)


func set_note(text: String) -> void:
	if _note:
		_note.text = text


func _process(delta: float) -> void:
	_flicker += delta * FLICKER_RATE
	if int(_flicker) != _frame:
		_frame = int(_flicker)
		queue_redraw()


## Drops (true) or lifts (false) the portcullis; solid at once, the bars catch up on screen.
func set_closed(value: bool) -> void:
	if closed == value:
		return
	closed = value
	_body.collision_layer = (Layers.WORLD | Layers.DOORS) if closed else 0
	set_physics_process(true)
	EventBus.prop_sounded.emit(&"gate", global_position)


func _physics_process(delta: float) -> void:
	var goal := 1.0 if closed else 0.0
	_drop = move_toward(_drop, goal, delta * (DROP_SPEED if closed else LIFT_SPEED))
	queue_redraw()
	if _drop == goal:
		set_physics_process(false)


func _draw() -> void:
	var up := Vector2(0, -HEIGHT)
	var side := (_b - _a).normalized()
	# A red threshold across the floor of the gate.
	var hx := ArenaTiles.TILE_SIZE.x * 0.5
	var hy := ArenaTiles.TILE_SIZE.y * 0.5
	for c in cells:
		var p := map.cell_to_world(c) - position
		draw_colored_polygon(PackedVector2Array([p + Vector2(0, -hy * 0.6), p + Vector2(hx * 0.6, 0), p + Vector2(0, hy * 0.6), p + Vector2(-hx * 0.6, 0)]), COLOR_THRESHOLD)
	# Heavy stone posts with a lit face and a shadowed face.
	for end: Vector2 in [_a, _b]:
		var w := side * POST_WIDTH * 0.5
		draw_colored_polygon(PackedVector2Array([end - w, end + w, end + w + up, end - w + up]), COLOR_STONE)
		draw_colored_polygon(PackedVector2Array([end, end + w, end + w + up, end + up]), COLOR_STONE_DARK)
		draw_line(end - w + up * 0.35, end + w + up * 0.35, COLOR_IRON, 1.0)
		draw_line(end - w + up * 0.75, end + w + up * 0.75, COLOR_IRON, 1.0)
	# The arch: a stone lintel that rises in the middle, iron-banded, with a skull plaque on top.
	var mid := (_a + _b) * 0.5 + up + Vector2(0, -ARCH_RISE)
	var la := _a + up - side * POST_WIDTH * 0.5
	var lb := _b + up + side * POST_WIDTH * 0.5
	draw_colored_polygon(PackedVector2Array([la, mid, lb, lb + Vector2(0, -4), mid + Vector2(0, -4), la + Vector2(0, -4)]), COLOR_STONE)
	draw_polyline(PackedVector2Array([la, mid, lb]), COLOR_IRON, 1.0)
	draw_polyline(PackedVector2Array([la + Vector2(0, -4), mid + Vector2(0, -4), lb + Vector2(0, -4)]), COLOR_STONE_DARK, 1.0)
	var plaque := mid + Vector2(0, -5)
	draw_circle(plaque, 4.0, COLOR_IRON)
	draw_circle(plaque, 3.0, COLOR_PLAQUE)
	draw_rect(Rect2(plaque + Vector2(-1.5, -1.5), Vector2(1, 1)), COLOR_IRON)
	draw_rect(Rect2(plaque + Vector2(0.5, -1.5), Vector2(1, 1)), COLOR_IRON)
	draw_line(plaque + Vector2(-1, 1.2), plaque + Vector2(1, 1.2), COLOR_IRON, 1.0)
	# Braziers on the posts.
	for end: Vector2 in [_a, _b]:
		var top := end + up + Vector2(0, -2)
		draw_rect(Rect2(top + Vector2(-2.5, -1), Vector2(5, 2)), COLOR_IRON)
		var h := 3.0 + float((_frame + int(end.x)) % 3)
		draw_colored_polygon(PackedVector2Array([top + Vector2(-2, -1), top + Vector2(2, -1), top + Vector2(0.5, -1 - h)]), Color(1.0, 0.55, 0.15))
		draw_colored_polygon(PackedVector2Array([top + Vector2(-1, -1), top + Vector2(1, -1), top + Vector2(0, -1 - h * 0.6)]), Color(1.0, 0.9, 0.5))
	# The portcullis: its teeth show under the lintel while raised; it drops when the fight starts.
	var length := _a.distance_to(_b)
	var count := maxi(2, int(length / BAR_STEP))
	var bottom := up * (1.0 - maxf(_drop, 0.18))
	for i in range(1, count):
		var p := _a.lerp(_b, float(i) / count)
		draw_line(p + up, p + bottom, COLOR_BAR if i % 2 == 0 else COLOR_BAR_DARK, 1.0)
		draw_line(p + bottom, p + bottom + Vector2(0, 1.5), COLOR_BAR, 1.0)
	draw_line(_a + bottom, _b + bottom, COLOR_BAR, 2.0)
	if _drop > 0.3:
		draw_line(_a + up * 0.5 + bottom * 0.5, _b + up * 0.5 + bottom * 0.5, COLOR_BAR_DARK, 1.0)
	if closed:
		draw_line(_a + bottom, _b + bottom, COLOR_SEALED, 1.0)
