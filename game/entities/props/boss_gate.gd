class_name BossGate
extends Node2D
## The gatehouse in one corridor mouth of the boss arena (FloorPlan.boss_gates), built of what the set is built of
## and standing on the walls either side (art/gatehouse_art.py, a picture per set and width). Raised, its portcullis
## is a row of teeth under the arch; BossArena drops it when the fight starts (solid for everyone, projectiles too)
## and lifts it when the boss falls. It never blocks sight: the bars are there to be seen through.
## Matt (Steam Deck playtest): the way in must read from across the room, hence the skull, the fires burning on
## both piers (LightMap lights the gate too) and the red threshold. (2027-01-01): gates must not float: no thin frames.

const SHEET: Texture2D = preload("res://assets/sprites/boss_gates.png")
const FRAME := Vector2(136, 148)
const ANCHOR := Vector2(60, 112)
## The widest gate painted (FloorGenerator.BOSS_GATE_MAX), in cells.
const WIDEST := 5
## How far a pier stands over the wall beside the gate, from its middle to the way through, and the top of its fire bowl.
const LAP := 13.0
const BOWL_OUT := 5.0
const BOWL_UP := 57.0
## Half its thickness: the picture's front edge is this far in front of the cells' middle line.
const HALF_DEPTH := 7.0
## The portcullis: how high it hangs, and the width between bars.
const HEIGHT := 38.0
const BAR_STEP := 5.0
## How much of it shows while it's raised.
const TEETH := 0.16
const DROP_SPEED := 7.0
const LIFT_SPEED := 2.0
const COLOR_BAR := Color("7a7f8a")
const COLOR_BAR_DARK := Color("2e3038")
const COLOR_SEALED := Color(1.0, 0.35, 0.25, 0.85)
const COLOR_THRESHOLD := Color(0.75, 0.12, 0.1)
const NOTE_UP := 80.0
## The fires flicker at this many redraws a second (cheap: a handful of gates per floor).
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
var _set: StringName = &"sewers"
## It runs along the grid's y axis (the wall on its up-left side).
var _mirrored := false
var _strips: Array[Node] = []
var _fires: Node2D
var _mat: Node2D


func setup(p_cells: Array, p_map: ArenaMap, set_id: StringName = &"") -> BossGate:
	map = p_map
	if GateWings.SETS.has(set_id):
		_set = set_id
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
	_mirrored = axis.y == 1
	y_sort_enabled = true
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
	# Strips in step with the wall tiles either side, so the piers stand in front of them.
	var from := 80.0 if cells.size() % 2 == 1 else 72.0
	var strips := StandingStrips.new().setup(-from, from, _ground, _paint)
	add_child(strips)
	_strips = strips.get_children()
	_fires = Node2D.new()
	_fires.position = Vector2(0, maxf(_a.y, _b.y) + 12.0)
	_fires.draw.connect(_draw_fires)
	add_child(_fires)
	_mat = Node2D.new()
	_mat.position = global_position
	_mat.draw.connect(_draw_threshold)
	SkillZone.ground_layer(get_parent()).add_child.call_deferred(_mat)
	tree_exited.connect(_mat.queue_free)
	_note = WorldPrompt.new()
	_note.position = Vector2(0, -NOTE_UP)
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
		_fires.queue_redraw()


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
	for strip in _strips:
		strip.queue_redraw()
	_mat.queue_redraw()
	if _drop == goal:
		set_physics_process(false)


## The ground a strip stands on: just past the front of the piers, so they cover the ends of the wall.
func _ground(x: float) -> float:
	return (-x if _mirrored else x) * 0.5 + HALF_DEPTH + 2.0


func _paint(strip: StandingStrips.Strip) -> void:
	_draw_portcullis(strip)
	var row := clampi(cells.size(), 1, WIDEST) - 1 + (WIDEST if _mirrored else 0)
	var foot := Vector2(FRAME.x - ANCHOR.x, ANCHOR.y) if _mirrored else ANCHOR
	var front := Vector2(HALF_DEPTH if _mirrored else -HALF_DEPTH, floorf(HALF_DEPTH * 0.5))
	StandingStrips.draw_slice(strip, SHEET, Rect2(Vector2(GateWings.SETS.find(_set), row) * FRAME, FRAME), front - foot)


## Square bars with a lit side, cross-bars, and a spike on each. What's raised is hidden behind the arch.
func _draw_portcullis(strip: StandingStrips.Strip) -> void:
	var up := Vector2(0, -HEIGHT)
	var bottom := up * (1.0 - maxf(_drop, TEETH))
	var count := maxi(3, int(absf(_b.x - _a.x) / BAR_STEP))
	for i in range(1, count):
		var p := _a.lerp(_b, float(i) / count).round()
		if p.x < strip.x0 or p.x >= strip.x1:
			continue
		strip.draw_rect(Rect2(p + up, Vector2(2, bottom.y - up.y)), COLOR_BAR_DARK)
		strip.draw_rect(Rect2(p + up, Vector2(1, bottom.y - up.y)), COLOR_BAR)
		strip.draw_rect(Rect2(p + bottom, Vector2(1, 2)), COLOR_BAR)
	for share: float in [0.0, 0.4, 0.8]:
		var at := bottom.lerp(bottom + up, share) + Vector2(0, -2)
		if at.y < up.y:
			break
		StandingStrips.draw_stroke(strip, _a + at + Vector2(0, 1), _b + at + Vector2(0, 1), COLOR_BAR_DARK, 1.0)
		StandingStrips.draw_stroke(strip, _a + at, _b + at, COLOR_SEALED if closed and share == 0.0 else COLOR_BAR, 1.0)


func _draw_fires() -> void:
	var along := (_b - _a) / maxf(1.0, absf(_b.x - _a.x))
	for side: float in [-1.0, 1.0]:
		var at := (along * (absf(_b.x - _a.x) * 0.5 + BOWL_OUT) * side + Vector2(0, -BOWL_UP)).round() - _fires.position
		var lick := (_frame + (0 if side < 0.0 else 2)) % 4
		FastDraw.disc(_fires, at + Vector2(0, -3), 12.0, Color(1.0, 0.6, 0.2, 0.12 + 0.02 * lick))
		for row: Array in [[4, 2, Color(0.9, 0.3, 0.1)], [3, 4 + lick % 2, Color(1.0, 0.55, 0.15)], [2, 6 + lick % 3, Color(1.0, 0.72, 0.25)], [1, 3 + lick % 2, Color(1.0, 0.95, 0.6)]]:
			var half := int(row[0])
			_fires.draw_rect(Rect2(at + Vector2(-half + (lick % 2 if half == 2 else 0), -int(row[1])), Vector2(half * 2, int(row[1]))), row[2])


## Worn red paint across the floor of the gate: brighter once it's down.
func _draw_threshold() -> void:
	var out := Vector2(5, 2.5) if _mirrored else Vector2(-5, 2.5)
	_mat.draw_colored_polygon(PackedVector2Array([_a - out, _b - out, _b + out, _a + out]), Color(COLOR_THRESHOLD, 0.6 if closed else 0.32))
