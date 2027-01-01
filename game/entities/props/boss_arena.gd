class_name BossArena
extends Node
## Locks the boss arena for the fight. The gates (BossGate) stay up until a contestant is inside the
## arena with the boss; then they drop, anyone still outside is pulled in (co-op: nobody watches
## from the corridor), and they lift again when the boss falls (or when nobody alive is left inside).
## On a floor with a quest (QuestTracker), the gates stay down until everything before the boss is done: the boss is
## the end of the floor's story, not a way round it (playtest 2026-12-16).

enum State { OPEN, SEALED, DONE }

## How close a contestant must be to a quest-held gate to read why it's shut.
const GATE_NOTE_RADIUS := 70.0
const GROUP := &"boss_arena"

var rect: Rect2i
var map: ArenaMap
var boss: EnemyBase
var gates: Array[BossGate] = []
var state := State.OPEN
## The gates are down because the floor's quest isn't finished.
var quest_held := false


func setup(p_rect: Rect2i, gate_cells: Array[Array], p_map: ArenaMap, world: Node, p_boss: EnemyBase, set_id: StringName = &"") -> BossArena:
	rect = p_rect
	map = p_map
	boss = p_boss
	name = "BossArena"
	for cells in gate_cells:
		var gate := BossGate.new().setup(cells, map, set_id)
		world.add_child(gate)
		gates.append(gate)
	return self


func _ready() -> void:
	add_to_group(GROUP)


## True for a point behind gates the floor's quest still holds shut (bots leave what's in there alone).
static func held_shut(tree: SceneTree, point: Vector2) -> bool:
	var arena := tree.get_first_node_in_group(GROUP) as BossArena if tree else null
	return arena != null and arena.state == State.OPEN and arena.quest_held and arena.contains(point)


## The gate cells the floor's quest holds shut right now (empty when the way in is open).
static func held_gates(tree: SceneTree) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var arena := tree.get_first_node_in_group(GROUP) as BossArena if tree else null
	if arena and arena.state == State.OPEN and arena.quest_held:
		for g in arena.gates:
			out.append_array(g.cells)
	return out


func contains(point: Vector2) -> bool:
	return rect.has_point(map.world_to_cell(point))


func _physics_process(_delta: float) -> void:
	if state == State.DONE:
		return
	if not is_instance_valid(boss) or boss.is_queued_for_deletion() or not boss.health.is_alive():
		if state == State.SEALED:
			for g in gates:
				g.set_closed(false)
			EventBus.boss_arena_opened.emit(boss if is_instance_valid(boss) else null)
		state = State.DONE
		return
	if state == State.OPEN and _hold_for_quest():
		return
	var someone_inside := false
	for p in PlayerRegistry.get_alive_players():
		if contains(p.global_position):
			someone_inside = true
			break
	if state == State.OPEN and someone_inside and contains(boss.global_position):
		_seal()
	elif state == State.SEALED and not someone_inside:
		# Everyone inside fell (a respawn lands outside): lift the gates so they can come back.
		state = State.OPEN
		for g in gates:
			g.set_closed(false)
		EventBus.boss_arena_reset.emit(boss)


## Keeps the gates down while the floor's quest still has main steps open (true while held), and
## says why on any gate a contestant walks up to.
func _hold_for_quest() -> bool:
	var quest := QuestTracker.of(get_tree())
	var held := quest != null and not quest.boss_open()
	if held != quest_held:
		quest_held = held
		for g in gates:
			g.set_closed(held)
			g.set_note("")
		if not held:
			EventBus.announcer_line.emit("The gates to %s are open. You did the errand first. Novel." % \
				(boss.definition.display_name if is_instance_valid(boss) and boss.definition else "the boss"))
	if not held:
		return false
	for g in gates:
		var near := false
		for p in PlayerRegistry.get_alive_players():
			if p.global_position.distance_to(g.global_position) < GATE_NOTE_RADIUS:
				near = true
		g.set_note(quest.gate_text() if near else "")
	return true


func _seal() -> void:
	state = State.SEALED
	var i := 0
	for p in PlayerRegistry.get_alive_players():
		if not contains(p.global_position):
			p.global_position = entry_point(p.global_position, i)
			i += 1
	for g in gates:
		g.set_closed(true)
	EventBus.boss_arena_sealed.emit(boss)


## Two cells inside the gate nearest to `from` (the i-th straggler lands a little to the side).
func entry_point(from: Vector2, i: int = 0) -> Vector2:
	var best := map.cell_to_world(rect.get_center())
	var best_d := INF
	for g in gates:
		for c in g.cells:
			for dir: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var inside := c + dir * 2
				if not rect.has_point(c + dir) or not rect.has_point(inside) or not map.layout.is_walkable(inside):
					continue
				var d := from.distance_squared_to(map.cell_to_world(c))
				if d < best_d:
					best_d = d
					best = map.cell_to_world(inside)
	return best + Vector2(6.0 * (i % 2 * 2 - 1) * ceili(i / 2.0), 0.0)
