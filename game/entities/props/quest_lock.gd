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
var _body: StaticBody2D
var _open := false


func setup_lock(p_runs: Array, approach: Vector2i, p_step: Dictionary, p_map: ArenaMap, p_world: Node2D) -> QuestLock:
	map = p_map
	world = p_world
	for run: Variant in p_runs:
		var cells: Array[Vector2i] = []
		for c: Vector2i in run:
			cells.append(c)
		runs.append(cells)
	approach_position = map.cell_to_world(approach)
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
		_prompt.text = "[%s] %s" % [Keybinds.short_label(&"interact"), str(step.get("verb", "UNLOCK")).to_upper()] if is_available() \
			else "LOCKED. NEEDS: %s" % needs_text().to_upper()
		if who.input.interact_pressed and get_tree().get_first_node_in_group("modal_prompt") == null:
			use(who)
	else:
		_prompt.text = "LOCKED" if _player_near(LABEL_RADIUS) else ""
	queue_redraw()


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
	var fog := get_tree().get_first_node_in_group("fog_of_war") as FogOfWar
	var minimap := get_tree().get_first_node_in_group("minimap") as Minimap
	for c in all_cells():
		map.open_cell(c)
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
	# A stout door with a brass padlock on each locked doorway, drawn up from the cell like a wall face.
	for run in runs:
		for c: Vector2i in run:
			var p := map.cell_to_world(c) - position
			var h := 18.0
			draw_rect(Rect2(p + Vector2(-7, -h), Vector2(14, h)), OUTLINE)
			draw_rect(Rect2(p + Vector2(-6, -h + 1), Vector2(12, h - 1)), Color("5a3a22"))
			draw_rect(Rect2(p + Vector2(-6, -h + 1), Vector2(12, 2)), Color("7a5232"))
			draw_rect(Rect2(p + Vector2(-1, -h + 1), Vector2(1, h - 1)), Color("3a2414"))
		var mid: Vector2i = run[run.size() / 2]
		var m := map.cell_to_world(mid) - position
		var pulse := 0.6 + 0.4 * sin(_t * 3.0) if is_available() else 1.0
		draw_rect(Rect2(m + Vector2(-3, -12), Vector2(6, 5)), OUTLINE)
		draw_rect(Rect2(m + Vector2(-2, -11), Vector2(4, 3)), Color(BRASS, pulse))
		draw_rect(Rect2(m + Vector2(-2, -14), Vector2(4, 2)), OUTLINE)
		draw_rect(Rect2(m + Vector2(-1, -14), Vector2(2, 1)), BRASS)
