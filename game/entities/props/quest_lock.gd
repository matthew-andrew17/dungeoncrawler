class_name QuestLock
extends QuestObject
## A quest `use` step with `lock`: the vault's doorways locked shut ('%' cells, FloorPlan.locks), with a
## stout door and a padlock drawn on them. Standing at a doorway with what it needs (the step's
## `requires`, e.g. the Study Key), press Interact: the doors open for good (ArenaMap.open_cell, like a
## cracked wall) and the sealed room shows in the fog.

var map: ArenaMap
var world: Node2D
## Each an Array[Vector2i] of adjacent locked cells (one per doorway).
var runs: Array[Array] = []
## Where you stand to unlock it (the floor cell in front of a doorway): bots walk here.
var approach_position := Vector2.ZERO
var approach_cell := Vector2i.ZERO
var _body: StaticBody2D
var _open := false

const WOOD_LEFT := Color("5a3a22")
const WOOD_RIGHT := Color("472d1a")
const WOOD_TOP := Color("7a5232")
const WOOD_SEAM := Color("3a2414")
const DOOR_DARK := Color("2e1c10")
const IRON := Color("2a2b30")


func setup_lock(p_runs: Array, approach: Vector2i, p_step: Dictionary, p_map: ArenaMap, p_world: Node2D) -> QuestLock:
	map = p_map
	world = p_world
	for run: Variant in p_runs:
		var cells: Array[Vector2i] = []
		for c: Vector2i in run:
			cells.append(c)
		runs.append(cells)
	approach_position = map.cell_to_world(approach)
	approach_cell = approach
	var front: Vector2i = all_cells()[0]
	for c in all_cells():
		if map.cell_to_world(c).y > map.cell_to_world(front).y:
			front = c
	# Half a pixel below the frontmost locked cell, so it sorts just after those wall tiles (like SecretWall).
	setup_step(map.cell_to_world(front) + Vector2(0, 0.5), p_step)
	return self


func all_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for run in runs:
		for c: Vector2i in run:
			out.append(c)
	return out


func _ready() -> void:
	super._ready()
	_prompt.position = Vector2(0, -34)
	_body = StaticBody2D.new()
	_body.collision_layer = Layers.WORLD
	_body.collision_mask = 0
	var hx := ArenaTiles.TILE_SIZE.x * 0.5
	var hy := ArenaTiles.TILE_SIZE.y * 0.5
	for c in all_cells():
		var p := map.cell_to_world(c) - position
		var poly := CollisionPolygon2D.new()
		poly.polygon = PackedVector2Array([p + Vector2(0, -hy), p + Vector2(hx, 0), p + Vector2(0, hy), p + Vector2(-hx, 0)])
		_body.add_child(poly)
	add_child(_body)
	if is_done():
		open_cells(false)


func _physics_process(delta: float) -> void:
	_t += delta
	if _open:
		return
	if is_done():
		open_cells(true)
		return
	var who: PlayerCharacter = null
	for c in all_cells():
		for p in PlayerRegistry.get_alive_players():
			var pc := p as PlayerCharacter
			if pc and pc.global_position.distance_to(map.cell_to_world(c)) <= USE_RADIUS + 8.0:
				who = pc
	if who:
		_show_needed()
		_prompt.position = _door_near(who.global_position) + Vector2(0, -34)
		_prompt.seen_at = who.global_position
		_prompt.text = "[%s] %s" % [Keybinds.short_label(&"interact"), str(step.get("verb", "UNLOCK")).to_upper()] if is_available() \
			else "LOCKED. NEEDS: %s" % needs_text().to_upper()
		if who.input.interact_pressed and get_tree().get_first_node_in_group("modal_prompt") == null:
			use(who)
	else:
		_prompt.icon = &""
		_prompt.seen_at = approach_position
		_prompt.text = "LOCKED" if _player_near(LABEL_RADIUS) else ""
	queue_redraw()


## The locked cell nearest to someone, from here (a room can have several doorways: the prompt goes to theirs).
func _door_near(from: Vector2) -> Vector2:
	var best := map.cell_to_world(all_cells()[0])
	for c in all_cells():
		if map.cell_to_world(c).distance_squared_to(from) < best.distance_squared_to(from):
			best = map.cell_to_world(c)
	return best - position


func use(by: Node) -> bool:
	if _open or tracker == null:
		return false
	if not is_available():
		_nag("Locked. Required: %s. The door has more integrity than most people here." % needs_text())
		return false
	if tracker.complete(step_id, by):
		open_cells(true)
		return true
	return false


## Unlocked: the doorways open for good (also used when resuming a floor where it was already opened).
func open_cells(with_effects: bool) -> void:
	if _open:
		return
	_open = true
	_prompt.text = ""
	if with_effects and not all_cells().is_empty():
		EventBus.prop_sounded.emit(&"door", map.cell_to_world(all_cells()[0]))
	var fog := get_tree().get_first_node_in_group("fog_of_war") as FogOfWar
	var minimap := get_tree().get_first_node_in_group("minimap") as Minimap
	map.open_cells(all_cells())
	for c in all_cells():
		if fog:
			fog.clear_wall(c)
		if minimap:
			minimap.refresh_cell(c)
		if with_effects:
			world.add_child.call_deferred(Puff.new().setup(map.cell_to_world(c), BRASS))
	if fog:
		fog.unseal_near(all_cells())
	if _body:
		_body.collision_layer = 0
	queue_redraw()


func _draw() -> void:
	if _open:
		return
	# Each locked cell is boarded up to the full height of the wall it stands in: an iso block of oak
	# planks with iron bands (it covers whatever wall art the map draws there), and the doorway's middle
	# cell carries a door frame and a brass padlock on the face that looks at the approach. Playtest
	# 2026-12-16: the old flat 14x18 door floated in the gap and read as a glitch.
	var hx := ArenaTiles.TILE_SIZE.x * 0.5
	var hy := ArenaTiles.TILE_SIZE.y * 0.5
	var pulse := 0.6 + 0.4 * sin(_t * 3.0) if is_available() else 1.0
	for run in runs:
		var mid: Vector2i = run[run.size() / 2]
		for c: Vector2i in run:
			var p := map.cell_to_world(c) - position
			var h := maxf(float(map.wall_art_height(c)), 10.0)
			var n := p + Vector2(0, -hy)
			var e := p + Vector2(hx, 0)
			var s := p + Vector2(0, hy)
			var w := p + Vector2(-hx, 0)
			var up := Vector2(0, -h)
			# Faces: the right one (s-e) looks down-right (+x), the left one (w-s) down-left (+y).
			draw_colored_polygon(PackedVector2Array([w, s, s + up, w + up]), WOOD_LEFT)
			draw_colored_polygon(PackedVector2Array([s, e, e + up, s + up]), WOOD_RIGHT)
			draw_colored_polygon(PackedVector2Array([n + up, e + up, s + up, w + up]), WOOD_TOP)
			# Plank seams down each face and two iron bands across both.
			for k in [0.25, 0.5, 0.75]:
				draw_line(w.lerp(s, k), w.lerp(s, k) + up, WOOD_SEAM, 1.0)
				draw_line(s.lerp(e, k), s.lerp(e, k) + up, WOOD_SEAM, 1.0)
			for band in [0.25, 0.75]:
				draw_polyline(PackedVector2Array([w + up * band, s + up * band, e + up * band]), IRON, 1.0)
			draw_polyline(PackedVector2Array([w, w + up, n + up, e + up, e, s, w]), OUTLINE, 1.0)
			draw_line(s, s + up, OUTLINE, 1.0)
			if c != mid:
				continue
			# The door frame and padlock go on the face the approach looks at (top cap if it's behind).
			var d := approach_cell - c
			var a := w
			var b := s
			if d.x > 0 and absi(d.x) >= absi(d.y):
				a = s
				b = e
			elif not (d.y > 0):
				var top := p + up
				_draw_padlock(top, pulse)
				continue
			var lo := a.lerp(b, 0.22)
			var hi := a.lerp(b, 0.78)
			var door_h := up * 0.82
			draw_colored_polygon(PackedVector2Array([lo, hi, hi + door_h, lo + door_h]), DOOR_DARK)
			draw_polyline(PackedVector2Array([lo, lo + door_h, hi + door_h, hi]), BRASS_DARK, 1.0)
			_draw_padlock(a.lerp(b, 0.5) + up * 0.45, pulse)


func _draw_padlock(at: Vector2, pulse: float) -> void:
	draw_rect(Rect2(at + Vector2(-3, -2), Vector2(6, 5)), OUTLINE)
	draw_rect(Rect2(at + Vector2(-2, -1), Vector2(4, 3)), Color(BRASS, pulse))
	draw_rect(Rect2(at + Vector2(-2, -4), Vector2(4, 2)), OUTLINE)
	draw_rect(Rect2(at + Vector2(-1, -4), Vector2(2, 1)), BRASS)
	draw_rect(Rect2(at + Vector2(-0.5, 0), Vector2(1, 1)), OUTLINE)
