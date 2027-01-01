class_name FloorGenerator
extends RefCounted
## Seeded, reproducible floor generation (pure logic: no scene access, unit tested).
## Pipeline (GAME_DESIGN §7): plan -> partition (BSP) -> room graph -> roles -> rooms (prefabs or
## procedural) -> corridors -> walls -> props -> encounters -> validate. If validation fails the
## floor is rebuilt from a derived sub-seed, so a seed always yields the same playable floor.

const MAX_ATTEMPTS := 16
const MIN_ROOM := 6
## Rooms at least this big can host a second pack.
const BIG_ROOM_AREA := 110
const PACK_SPREAD := 2
const NO_CELL := Vector2i(-1, -1)
## What each cell of wall missing behind a doorway costs as a place for the exit, in cells of distance.
const EXIT_NARROW_WALL := 50.0
## Cells of wall a doorway takes up.
const EXIT_WIDTH := 5
## The walls raised for an exit out in the open, the best first: cells along it, and deep.
const EXIT_WALLS: Array[Vector2i] = [Vector2i(7, 2), Vector2i(5, 2)]
const VOID := 32
const FLOOR := 46
const WALL := 35
const DOOR := 43
const SECRET := 37
## Corridor mouths up to this wide get a door (or a secret wall); corridors are two cells wide.
const DOOR_MAX_WIDTH := 3
## The boss arena: at most this many cells a side (big enough to dodge a charge, small enough to
## stay frantic), in the roomiest leaf among the farthest from the start. Its openings get gates
## (BossGate) that shut once a contestant is inside with the boss; a side opening wider than
## BOSS_GATE_MAX is walled off unless it's the only way in.
const BOSS_ARENA_MAX := 15
const BOSS_ARENA_GOOD := 12
const BOSS_GATE_MAX := 5
const BOSS_GATE_WIDTH := 3
const HIDDEN_ROOM_CRATES := 2
## Open plan: share of combat rooms walled in as meeting rooms.
const OPEN_PLAN_WALLED := 0.45
## Open plan cubicle banks (_cubicle_bank): cubicles per side, aisle width between banks, share of
## grid slots used, and the chance a bank has desks on one side only.
const BANK_CUBICLES := 3
const BANK_AISLE := 3
const BANK_CHANCE := 0.85
const BANK_ONE_SIDED := 0.25
## Chance of a plant, cooler or copier standing at the end of a bank.
const PARTITION_PROP_CHANCE := 0.35
## Racking rows (open_plan_banks "racking"): the longest run, the aisle between rows, and the cross aisle
## where a row breaks.
const RACK_RUN := 8
const RACK_AISLE := 3
const RACK_CROSS_AISLE := 3
const CLUSTER_ENDS: Array[StringName] = [&"plant", &"cooler", &"copier", &"plant"]
## Safe-room furniture (FloorPlan.furniture, SpriteMeta.PROPS sprites): the Green Room is a TV green
## room, the Guild Hall a training gym. Pieces stand against the walls, clear of doors and the
## concierge / coach, never closing off the room; each kind once before any repeats.
const SAFE_ROOM_FURNITURE := {
	"green_room": [&"gr_sofa", &"gr_snacks", &"gr_vanity", &"gr_rack", &"gr_tv", &"plant", &"cooler"],
	"guild": [&"gh_weapon_rack", &"gh_dummy", &"gh_weights", &"gh_bench", &"gh_target", &"gh_playbook"],
}
## About one piece per this many floor cells, at most SAFE_ROOM_FURNITURE_MAX.
const SAFE_ROOM_FURNITURE_CELLS := 9
const SAFE_ROOM_FURNITURE_MAX := 10
## Manor: rooms this far apart (the shared wall) are joined by a doorway instead of a corridor.
const MANOR_WALL_MAX := 3
## Boss arenas (_dress_arena): cells from one piece to the next.
const ARENA_GAP := 2
## What a chair can be drawn up to, and from how far (a recital's back row).
const CHAIRS_FACE: Array[StringName] = [&"m_table", &"m_piano", &"b_table", &"a_table"]
const CHAIR_SEES := 4
## Cells round the middle that stay bare, for the fight.
const ARENA_CLEAR := 4.0
const ARENA_PIECES_MIN := 4
## Scenes on bare ground (_fill_bare_ground): the smallest empty square worth filling, and the most per floor.
const SCENE_SQUARE := 8
const SCENES_PER_FLOOR := 8
## Set dressing (_dress_rooms): most wall pieces in a room, and floor cells per group of centre pieces.
const WALL_DRESSING_MAX := 9
const CENTRE_DRESSING_AREA := 55
const BARE_ROOM_AREA := 200
## One floor holds at most this many of the same fight room.
const PREFAB_USES_MAX := 2
## Caverns: per-pass chance that open-adjacent rock is eaten, and the rock column chance.
const CAVE_EROSION: Array[float] = [0.45, 0.3, 0.2]
const CAVE_COLUMNS := 0.04
## Wilds (outdoor sets): the open ground grows out from the rooms and paths in these passes (chance
## per bordering cell), then trees stand in it and ponds sit in the middle of it (CAMPAIGN.md §4).
const WILDS_GROWTH: Array[float] = [0.95, 0.85, 0.7, 0.55, 0.4, 0.25]
const WILDS_TREES := 0.07
## Cells between clipped topiary on a tidy_trees set (the Grounds).
const TOPIARY_STEP := 4
const WILDS_PONDS_PER_100 := 0.9
## A wilds building's inside, in cells (width and height are picked from these).
const HUT_SIZES: Array[Vector2i] = [Vector2i(4, 3), Vector2i(5, 3), Vector2i(4, 4), Vector2i(5, 4), Vector2i(3, 4)]
## Dungeon rooms (_roughen_rooms): chance per corner of a shaped cut (up to this many cells), per
## side of the wall stepping in, and per side of an alcove.
# Rivers (BiomeDefinition.rivers): channel width, the walkway on each bank, how often it bends (never
# twice within RIVER_REACH), room around protected rooms, bridge spacing and count.
const RIVER_WIDTH := 2
const RIVER_BANK := 2
const RIVER_BEND := 0.22
const RIVER_REACH := 5
const RIVER_MARGIN := 2
const RIVER_TRIES := 40
const RIVER_BRIDGE_GAP := 7
const RIVER_BRIDGES_MIN := 2
const RIVER_BRIDGES_MAX := 4
const PIT := 126
const ROUGH_CORNER_CHANCE := 0.8
const ROUGH_CORNER_MAX := 3
## Largest rounded corner (radius in cells).
const ROUGH_ROUND_MAX := 5
const ROUGH_NOTCH_CHANCE := 0.45
const ROUGH_ALCOVE_CHANCE := 0.4

var biome: BiomeDefinition
## Optional season org: scales floor size and encounter budget.
var org: OrgDefinition = null
## The season's final floor: the biome boss guards the stairs room (and the budget shrinks).
var boss_floor := false
## Whether the boss floor is the season's final one (its exit wins the run) rather than the last
## floor of an earlier set (its exit leads on to the next set).
var finale := true
## Whether the floor gets a Green Room (safe room with the shop and a save point; the run sets it from
## StoryBook.has_green_room).
var with_green_room := true
## A class Guild Hall (safe room with a coach who sells skill ranks for gold; it opens for a class
## once a contestant of that class has retired). The run turns it on from the Casting Call floor.
var with_guild := false
## The season's floors against the show's usual ones (StoryBook.floor_size): the budget grows with the area.
var size_mult := 1.0
## Validation errors of the last attempt (empty when generation succeeded).
## The floor's quest steps (StoryBook chapter `steps`, QuestLog); placed by _place_quest, by hash only.
var quest_steps: Array = []
var last_errors := PackedStringArray()

var _rng := RandomNumberGenerator.new()
var _w := 0
var _h := 0
var _cells := PackedByteArray()
var _plan: FloorPlan
## Per room: marker cells from its prefab, keyed by marker char.
var _markers: Array[Dictionary] = []
var _occupied := {}
## The walkway cells right beside a river: kept clear of props, so you can always walk along the water.
var _riverside := {}
var _prefab_uses := {}
## Open plan: furniture clusters to place once props are placed ({cells, kinds}).
var _furniture_rows: Array[Dictionary] = []
## Open plan: meeting rooms (grown past their wall ring); furniture stays out of them.
var _walled_rects: Array[Rect2i] = []
## Prefab dressing cells -> their sprite.
var _dressing := {}


func _init(p_biome: BiomeDefinition, p_org: OrgDefinition = null) -> void:
	biome = p_biome
	org = p_org


func generate(depth: int, floor_seed: int) -> FloorPlan:
	var plan: FloorPlan = null
	for attempt in MAX_ATTEMPTS:
		_rng.seed = hash("%s:%d:%d:%d" % [biome.id, floor_seed, depth, attempt])
		plan = _build(depth, floor_seed)
		plan.attempts = attempt + 1
		last_errors = plan.validate()
		if last_errors.is_empty():
			return plan
	push_warning("FloorGenerator: seed %d depth %d failed validation: %s" % [floor_seed, depth, last_errors])
	return plan


func _build(depth: int, floor_seed: int) -> FloorPlan:
	_plan = FloorPlan.new()
	_plan.biome_id = biome.id
	_plan.depth = depth
	_plan.floor_seed = floor_seed
	var size := biome.floor_size(depth)
	if org:
		size = Vector2i(roundi(size.x * org.floor_size_mult * size_mult), roundi(size.y * org.floor_size_mult * size_mult))
	_w = size.x
	_h = size.y
	_plan.width = _w
	_plan.height = _h
	_cells = PackedByteArray()
	_cells.resize(_w * _h)
	_cells.fill(VOID)
	_markers.clear()
	_occupied.clear()
	_riverside.clear()
	_prefab_uses.clear()
	_furniture_rows.clear()
	_walled_rects.clear()
	_dressing.clear()

	var leaves := _partition(Rect2i(1, 1, _w - 2, _h - 2))
	var adjacency := _room_graph(leaves)
	var roles := _assign_roles(leaves, adjacency)
	for i in leaves.size():
		_place_room(leaves[i], roles[i], depth)
	match biome.layout_style:
		"open_plan":
			_open_plan()
		"manor":
			for e in _plan.edges:
				_manor_doorway(e.x, e.y)
		_:
			for e in _plan.edges:
				_carve_corridor(_plan.rooms[e.x].center, _plan.rooms[e.y].center)
			if biome.layout_style == "dungeon":
				_roughen_rooms()
	if biome.layout_style == "caverns":
		_erode_caverns()
	elif biome.layout_style == "wilds":
		_grow_wilds()
	_run_rivers()
	_wrap_walls()
	_add_green_room_doors()
	_gate_boss_arena()
	_pick_exit()
	_hide_vault(adjacency)
	_place_props(depth)
	_place_boss()
	_populate(depth)
	_lock_quest_vault()
	_plan.rows = _to_rows()
	_place_story()
	_place_npc()
	_place_quest()
	_place_hazards(depth)
	_furnish_safe_rooms()
	_dress_rooms()
	return _plan


# --- Partition and room graph ---

func _partition(root: Rect2i) -> Array[Rect2i]:
	var out: Array[Rect2i] = []
	var stack: Array[Rect2i] = [root]
	while not stack.is_empty():
		var r: Rect2i = stack.pop_back()
		var split_x := r.size.x > biome.max_leaf
		var split_y := r.size.y > biome.max_leaf
		if not split_x and not split_y:
			out.append(r)
			continue
		if split_x and split_y:
			split_x = r.size.x > r.size.y or (r.size.x == r.size.y and _rng.randf() < 0.5)
		if split_x:
			var cut := _rng.randi_range(biome.min_leaf, r.size.x - biome.min_leaf)
			stack.append(Rect2i(r.position, Vector2i(cut, r.size.y)))
			stack.append(Rect2i(r.position + Vector2i(cut, 0), Vector2i(r.size.x - cut, r.size.y)))
		else:
			var cut := _rng.randi_range(biome.min_leaf, r.size.y - biome.min_leaf)
			stack.append(Rect2i(r.position, Vector2i(r.size.x, cut)))
			stack.append(Rect2i(r.position + Vector2i(0, cut), Vector2i(r.size.x, r.size.y - cut)))
	return out


## Minimum spanning tree over leaf centres (Prim) plus a few short extra edges for loops.
func _room_graph(leaves: Array[Rect2i]) -> Array[PackedInt32Array]:
	var n := leaves.size()
	var adjacency: Array[PackedInt32Array] = []
	adjacency.resize(n)
	var in_tree := {0: true}
	var linked := {}
	while in_tree.size() < n:
		var best := Vector2i(-1, -1)
		var best_d := INF
		for a: int in in_tree:
			for b in n:
				if in_tree.has(b):
					continue
				var d := _leaf_distance(leaves, a, b)
				if d < best_d:
					best_d = d
					best = Vector2i(a, b)
		in_tree[best.y] = true
		_link(adjacency, linked, best)
	var extra: Array[Dictionary] = []
	for a in n:
		for b in range(a + 1, n):
			if not linked.has(Vector2i(a, b)):
				extra.append({"pair": Vector2i(a, b), "d": _leaf_distance(leaves, a, b)})
	extra.sort_custom(func(p: Dictionary, q: Dictionary) -> bool: return p.d < q.d)
	var loops := roundi(n * biome.loop_fraction)
	for i in mini(loops, extra.size()):
		_link(adjacency, linked, extra[i].pair)
	return adjacency


func _link(adjacency: Array[PackedInt32Array], linked: Dictionary, pair: Vector2i) -> void:
	var key := Vector2i(mini(pair.x, pair.y), maxi(pair.x, pair.y))
	linked[key] = true
	adjacency[pair.x].append(pair.y)
	adjacency[pair.y].append(pair.x)
	_plan.edges.append(key)


func _leaf_distance(leaves: Array[Rect2i], a: int, b: int) -> float:
	return Vector2(leaves[a].get_center()).distance_to(Vector2(leaves[b].get_center()))


## Start and stairs sit at the two ends of the graph's longest path; a dead end becomes the vault.
func _assign_roles(leaves: Array[Rect2i], adjacency: Array[PackedInt32Array]) -> PackedStringArray:
	var n := leaves.size()
	var a := _farthest(leaves, adjacency, _rng.randi() % n)
	var b := _farthest(leaves, adjacency, a)
	if _rng.randf() < 0.5:
		var t := a
		a = b
		b = t
	var roles := PackedStringArray()
	roles.resize(n)
	roles.fill("combat")
	if boss_floor:
		b = _roomiest_far_leaf(leaves, adjacency, a, b)
	roles[a] = "start"
	roles[b] = "stairs"
	_plan.critical_path = _path(adjacency, a, b)
	var dead_ends: Array[int] = []
	var off_path: Array[int] = []
	for i in n:
		if i == a or i == b:
			continue
		if adjacency[i].size() == 1:
			dead_ends.append(i)
		if not _plan.critical_path.has(i):
			off_path.append(i)
	var pool := dead_ends if not dead_ends.is_empty() else off_path
	if not pool.is_empty():
		roles[pool[_rng.randi() % pool.size()]] = "vault"
	if with_green_room:
		var green := _pick_green_room(roles, adjacency, a)
		if green >= 0:
			roles[green] = "green_room"
	if with_guild:
		var guild := _pick_guild(roles, adjacency)
		if guild >= 0:
			roles[guild] = "guild"
	return roles


## A plain combat room off the critical path, ideally a dead end (a side trip, like the vault).
func _pick_guild(roles: PackedStringArray, adjacency: Array[PackedInt32Array]) -> int:
	var best := -1
	var best_score := INF
	for i in roles.size():
		if roles[i] != "combat":
			continue
		var score := (0.0 if adjacency[i].size() == 1 else 1.0) + (3.0 if _plan.critical_path.has(i) else 0.0) + _rng.randf()
		if score < best_score:
			best_score = score
			best = i
	return best


## A plain combat room roughly halfway (in room hops) between start and stairs, preferably off the
## critical path, so the safe room is a detour you choose rather than a corridor you run through.
func _pick_green_room(roles: PackedStringArray, adjacency: Array[PackedInt32Array], start: int) -> int:
	var dist := _bfs(adjacency, start)
	var half := (_plan.critical_path.size() - 1) * 0.5
	var best := -1
	var best_score := INF
	for i in roles.size():
		if roles[i] != "combat" or dist[i] <= 1:
			continue
		var score := absf(dist[i] - half) + (1.5 if _plan.critical_path.has(i) else 0.0) + _rng.randf() * 0.5
		if score < best_score:
			best_score = score
			best = i
	return best


func _bfs(adjacency: Array[PackedInt32Array], from: int) -> PackedInt32Array:
	var dist := PackedInt32Array()
	dist.resize(adjacency.size())
	dist.fill(-1)
	dist[from] = 0
	var queue: Array[int] = [from]
	while not queue.is_empty():
		var c: int = queue.pop_front()
		for nb in adjacency[c]:
			if dist[nb] < 0:
				dist[nb] = dist[c] + 1
				queue.append(nb)
	return dist


func _farthest(leaves: Array[Rect2i], adjacency: Array[PackedInt32Array], from: int) -> int:
	var dist := _bfs(adjacency, from)
	var best := from
	for i in dist.size():
		if dist[i] > dist[best] or (dist[i] == dist[best] and _leaf_distance(leaves, from, i) > _leaf_distance(leaves, from, best)):
			best = i
	return best


## Boss floors: the leaf (as far from the start as b, or one step closer) with the most room for
## an arena, capped at BOSS_ARENA_GOOD so a huge leaf doesn't beat a far one; b wins ties.
func _roomiest_far_leaf(leaves: Array[Rect2i], adjacency: Array[PackedInt32Array], a: int, b: int) -> int:
	var dist := _bfs(adjacency, a)
	var room := func(i: int) -> int: return mini(mini(leaves[i].size.x, leaves[i].size.y) - 2, BOSS_ARENA_GOOD)
	var best := b
	for i in leaves.size():
		if i != a and dist[i] >= dist[b] - 1 and room.call(i) > room.call(best):
			best = i
	return best


func _path(adjacency: Array[PackedInt32Array], from: int, to: int) -> PackedInt32Array:
	var parent := {from: -1}
	var queue: Array[int] = [from]
	while not queue.is_empty():
		var c: int = queue.pop_front()
		if c == to:
			break
		for nb in adjacency[c]:
			if not parent.has(nb):
				parent[nb] = c
				queue.append(nb)
	var path := PackedInt32Array()
	var c := to
	while c != -1:
		path.insert(0, c)
		c = parent[c]
	return path


# --- Rooms ---

func _place_room(leaf: Rect2i, role: String, depth: int) -> void:
	var avail := leaf.size - Vector2i(2, 2)
	var rows := PackedStringArray()
	var prefab_id := &"procedural"
	var dressing := {}
	var boss_arena := role == "stairs" and boss_floor
	if not boss_arena and (role != "combat" or _rng.randf() < biome.prefab_chance):
		var picked := _pick_prefab(role, depth, avail)
		if not picked.is_empty():
			rows = picked.rows
			dressing = picked.dressing
			prefab_id = picked.id
	if rows.is_empty():
		rows = _procedural_room(avail, role)
	var size := Vector2i(rows[0].length(), rows.size())
	var pos := leaf.position + Vector2i.ONE + Vector2i(_rng.randi_range(0, avail.x - size.x), _rng.randi_range(0, avail.y - size.y))
	if role == "green_room":
		_plan.green_room = _plan.rooms.size()
	if role == "guild":
		_plan.guild_room = _plan.rooms.size()
	var rect := Rect2i(pos, size)
	_stamp(rows, pos, dressing)
	if biome.layout_style == "manor" and not boss_arena:
		# Manor rooms fill their whole leaf (the prefab sits inside), so neighbours share thick walls.
		rect = Rect2i(leaf.position + Vector2i.ONE, avail)
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				if _cell_at(Vector2i(x, y)) == VOID:
					_set_cell(Vector2i(x, y), FLOOR)
	_plan.rooms.append({"rect": rect, "role": role, "prefab": prefab_id, "center": rect.position + rect.size / 2})


func _pick_prefab(role: String, depth: int, avail: Vector2i) -> Dictionary:
	var options: Array[Dictionary] = []
	var total := 0.0
	for p in biome.prefabs_with_tag(role, depth):
		# Few rooms fit a small slot, so it kept getting the same one: after two it gets a plain dressed room.
		if role == "combat" and int(_prefab_uses.get(p.id, 0)) >= PREFAB_USES_MAX:
			continue
		var s := p.size()
		# Each earlier use on this floor quarters the weight, so floors don't repeat one room.
		var w := p.weight * pow(0.25, int(_prefab_uses.get(p.id, 0)))
		for transpose: bool in [false, true]:
			var ts := Vector2i(s.y, s.x) if transpose else s
			if ts.x <= avail.x and ts.y <= avail.y:
				options.append({"prefab": p, "transpose": transpose, "weight": w})
				total += w
	if options.is_empty():
		return {}
	var roll := _rng.randf() * total
	var choice: Dictionary = options[options.size() - 1]
	for o in options:
		roll -= float(o.weight)
		if roll <= 0.0:
			choice = o
			break
	var prefab: RoomPrefab = choice.prefab
	_prefab_uses[prefab.id] = int(_prefab_uses.get(prefab.id, 0)) + 1
	var flip_x := _rng.randf() < 0.5
	var flip_y := _rng.randf() < 0.5
	return {"rows": prefab.transformed_rows(choice.transpose, flip_x, flip_y), "id": prefab.id,
		"dressing": RoomPrefab.turned_dressing(prefab.dressing, choice.transpose, flip_x, flip_y)}


## A plain rectangle with optional pillars or a sludge pool and a few crates. The boss arena uses
## the whole leaf, up to BOSS_ARENA_MAX a side.
func _procedural_room(avail: Vector2i, role: String) -> PackedStringArray:
	var w := _rng.randi_range(maxi(MIN_ROOM, int(avail.x * 0.6)), avail.x)
	var h := _rng.randi_range(maxi(MIN_ROOM, int(avail.y * 0.6)), avail.y)
	if role == "stairs" and boss_floor:
		w = mini(avail.x, BOSS_ARENA_MAX)
		h = mini(avail.y, BOSS_ARENA_MAX)
	var grid: Array[PackedByteArray] = []
	for y in h:
		var line := PackedByteArray()
		line.resize(w)
		line.fill(FLOOR)
		grid.append(line)
	var center := Vector2i(w / 2, h / 2)
	if w >= 10 and h >= 10 and _rng.randf() < 0.6:
		for c: Vector2i in [Vector2i(2, 2), Vector2i(w - 3, 2), Vector2i(2, h - 3), Vector2i(w - 3, h - 3)]:
			grid[c.y][c.x] = "O".unicode_at(0)
	elif role == "combat" and w >= 9 and h >= 9 and _rng.randf() < 0.5:
		var pool := Vector2i(maxi(2, w / 3), maxi(2, h / 3))
		for y in pool.y:
			for x in pool.x:
				grid[center.y - pool.y / 2 + y][center.x - pool.x / 2 + x] = "~".unicode_at(0)
	match role:
		"start": grid[center.y][center.x] = "P".unicode_at(0)
		"stairs": grid[center.y][center.x] = "S".unicode_at(0)
		"vault": grid[center.y][center.x] = "c".unicode_at(0)
		"green_room": grid[center.y][center.x] = "G".unicode_at(0)
		"guild": grid[center.y][center.x] = "K".unicode_at(0)
	if role == "combat":
		for n in _rng.randi_range(0, 1):
			var c := Vector2i(_rng.randi_range(1, w - 2), _rng.randi_range(1, h - 2))
			if grid[c.y][c.x] == FLOOR:
				grid[c.y][c.x] = "b".unicode_at(0)
	var rows := PackedStringArray()
	for line in grid:
		rows.append(line.get_string_from_ascii())
	return rows


func _stamp(rows: PackedStringArray, pos: Vector2i, dressing: Dictionary = {}) -> void:
	var markers := {"e": [], "b": [], "t": [], "c": [], "dressing": []}
	for y in rows.size():
		for x in rows[y].length():
			var ch := rows[y][x]
			var cell := pos + Vector2i(x, y)
			match ch:
				"P":
					_plan.start_cell = cell
					ch = "."
				"S":
					_plan.stairs_cell = cell
					ch = "."
				"G":
					_plan.terminal_cell = cell
					_occupied[cell] = true
					ch = "."
				"K":
					_plan.guild_cell = cell
					_occupied[cell] = true
					ch = "."
				"e", "b", "t", "c":
					(markers[ch] as Array).append(cell)
					ch = "."
			if dressing.has(ch):
				(markers.dressing as Array).append(cell)
				_dressing[cell] = str(dressing[ch])
				ch = "."
			_set_cell(cell, ch.unicode_at(0))
	_markers.append(markers)


# --- Layout styles ---

## Open plan: the whole floor is open. Some rooms (always the Green Room and the vault) get a wall
## ring with gaps, like meeting rooms on an office floor; the open space between them gets banks of
## cubicles on a grid with straight aisles between them (spaced so they can never close anything off).
func _open_plan() -> void:
	for i in _plan.rooms.size():
		var role: String = _plan.rooms[i].role
		var safe := role == "green_room" or role == "guild"
		var walled := safe or role == "vault" or (role == "combat" and _rng.randf() < OPEN_PLAN_WALLED)
		if walled:
			_walled_rects.append((_plan.rooms[i].rect as Rect2i).grow(3))
			_wall_ring(_plan.rooms[i].rect, 1 if role == "vault" else _rng.randi_range(1, 2) if safe else 2)
	for y in range(1, _h - 1):
		for x in range(1, _w - 1):
			if _cell_at(Vector2i(x, y)) == VOID:
				_set_cell(Vector2i(x, y), FLOOR)
	# Cubicle banks in the open space between rooms, on a grid so the gaps between them line up into
	# straight aisles (BANK_AISLE wide) that run the length of the floor.
	# Banks stand in columns (so the gaps between columns are long straight aisles) and stack down
	# each column wherever they fit, a cross aisle apart. A spot too cramped for a full bank tries a
	# shorter one; nothing else stands in the aisles.
	var pitch_x := BANK_CUBICLES * 3 + 1 + BANK_AISLE
	if biome.open_plan_banks == "racking":
		_racking_rows()
		return
	for x0 in range(2 + _rng.randi_range(0, BANK_AISLE), _w - 4, pitch_x):
		var y := 2
		while y < _h - 4:
			var placed := false
			for cubicles in range(BANK_CUBICLES, 1, -1):
				if _cubicle_bank(Vector2i(x0, y + 1), cubicles, _rng.randf() < BANK_CHANCE):
					placed = true
					break
			y += 3 + BANK_AISLE if placed else 1


## Warehouse racking (BiomeDefinition.open_plan_banks "racking", the Loading Docks): long rows of
## shelving on a regular grid, so the open floor reads as aisles (Matt's Steam Deck note: "lacks visual
## structure... there are no shelves"). Each row is a spine with a rack on every cell of both sides; rows
## stand RACK_AISLE apart and break every RACK_RUN cells for a cross aisle. A row only goes where its
## whole footprint and a ring round it is free (_bank_space), so it never closes anything off; a
## shorter row tries where a long one won't fit.
func _racking_rows() -> void:
	var pitch_y := 3 + RACK_AISLE
	for y in range(3 + _rng.randi_range(0, 1), _h - 4, pitch_y):
		var x := 2
		while x < _w - 4:
			var placed := 0
			for length in range(RACK_RUN, 2, -1):
				if _rack_row(Vector2i(x, y), length):
					placed = length
					break
			x += placed + RACK_CROSS_AISLE if placed > 0 else 1


## One row of racking `length` cells long along `spine` (x from spine.x). False if it doesn't fit.
func _rack_row(spine: Vector2i, length: int) -> bool:
	for y in range(spine.y - 2, spine.y + 3):
		for x in range(spine.x - 1, spine.x + length + 1):
			if not _bank_space(Vector2i(x, y)):
				return false
	for x in range(spine.x, spine.x + length):
		_set_cell(Vector2i(x, spine.y), WALL)
		for side: int in [-1, 1]:
			_furniture_rows.append({"cells": [Vector2i(x, spine.y + side)], "kinds": [&"desk"], "snug": true, "facing": Vector2i(0, side)})
	if _rng.randf() < PARTITION_PROP_CHANCE:
		var end := Vector2i(spine.x - 1, spine.y) if _rng.randf() < 0.5 else Vector2i(spine.x + length, spine.y)
		_furniture_rows.append({"cells": [end], "kinds": [&"copier"], "snug": true})
	return true


## One bank of `cubicles` cubicles a side: a partition spine along `spine` (x from spine.x), short
## partitions every third cell on both sides, and a desk against the spine in each cubicle, with
## the cell beside it left open (the chair); its monitor faces away from the spine. Sometimes one-sided, sometimes with a plant, cooler or
## copier at an end. False unless the whole footprint and a one-cell ring round it is bank space,
## so it never closes anything off. With `build` false it only checks (the spot stays empty).
func _cubicle_bank(spine: Vector2i, cubicles: int, build: bool) -> bool:
	var width := cubicles * 3 + 1
	for y in range(spine.y - 2, spine.y + 3):
		for x in range(spine.x - 1, spine.x + width + 1):
			if not _bank_space(Vector2i(x, y)):
				return false
	if not build:
		return true
	var sides: Array[int] = [-1, 1]
	if _rng.randf() < BANK_ONE_SIDED:
		sides.remove_at(_rng.randi_range(0, 1))
	for x in range(spine.x, spine.x + width):
		_set_cell(Vector2i(x, spine.y), WALL)
	for side in sides:
		for i in cubicles + 1:
			_set_cell(Vector2i(spine.x + i * 3, spine.y + side), WALL)
		# One row per desk: a desk that can't stand (the exit landed beside it) leaves only its own
		# cubicle empty.
		for i in cubicles:
			_furniture_rows.append({"cells": [Vector2i(spine.x + i * 3 + 1, spine.y + side)], "kinds": [&"desk"], "snug": true, "facing": Vector2i(0, side)})
	if _rng.randf() < PARTITION_PROP_CHANCE:
		var end := Vector2i(spine.x - 1, spine.y) if _rng.randf() < 0.5 else Vector2i(spine.x + width, spine.y)
		_furniture_rows.append({"cells": [end], "kinds": [CLUSTER_ENDS[_rng.randi_range(0, CLUSTER_ENDS.size() - 1)]], "snug": true})
	return true


## Floor a cubicle bank may cover: open floor outside meeting rooms, in the open, an open combat room
## or the start room, clear of the start cell and the stairs (whose room is never used: the exit is
## picked after the layout).
func _bank_space(cell: Vector2i) -> bool:
	if _cell_at(cell) != FLOOR or cell.x < 2 or cell.y < 2 or cell.x >= _w - 2 or cell.y >= _h - 2:
		return false
	if _cell_distance(cell, _plan.start_cell) < 6.0 or _cell_distance(cell, _plan.stairs_cell) < 5.0:
		return false
	for r in _walled_rects:
		if r.has_point(cell):
			return false
	var room := _plan.room_at(cell)
	if room < 0:
		return true
	if not _plan.rooms[room].role in ["combat", "start"]:
		return false
	for cells: Array in (_markers[room] as Dictionary).values():
		if cells.has(cell):
			return false
	return true


## A wall ring just outside a room with `gaps` two-cell openings on random sides that face open floor.
func _wall_ring(rect: Rect2i, gaps: int) -> void:
	var ring := rect.grow(1)
	for x in range(ring.position.x, ring.end.x):
		for y: int in [ring.position.y, ring.end.y - 1]:
			_set_cell(Vector2i(x, y), WALL)
	for y in range(ring.position.y, ring.end.y):
		for x: int in [ring.position.x, ring.end.x - 1]:
			_set_cell(Vector2i(x, y), WALL)
	var sides := [0, 1, 2, 3]
	for i in range(sides.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var t: int = sides[i]
		sides[i] = sides[j]
		sides[j] = t
	var made := 0
	for side: int in sides:
		if made >= gaps:
			break
		var horizontal := side < 2
		var span := rect.size.x if horizontal else rect.size.y
		if span < 4:
			continue
		var at := _rng.randi_range(1, span - 3)
		var a: Vector2i
		var outward: Vector2i
		match side:
			0: a = Vector2i(rect.position.x + at, ring.position.y); outward = Vector2i.UP
			1: a = Vector2i(rect.position.x + at, ring.end.y - 1); outward = Vector2i.DOWN
			2: a = Vector2i(ring.position.x, rect.position.y + at); outward = Vector2i.LEFT
			_: a = Vector2i(ring.end.x - 1, rect.position.y + at); outward = Vector2i.RIGHT
		var b := a + (Vector2i.RIGHT if horizontal else Vector2i.DOWN)
		var out := a + outward
		if out.x < 1 or out.y < 1 or out.x >= _w - 1 or out.y >= _h - 1:
			continue
		_set_cell(a, FLOOR)
		_set_cell(b, FLOOR)
		made += 1


## True if no room (or its wall ring) is within `margin` cells and the cell is off the outer border.
func _open_space(cell: Vector2i, margin: int) -> bool:
	if cell.x < margin or cell.y < margin or cell.x >= _w - margin or cell.y >= _h - margin:
		return false
	for room in _plan.rooms:
		if (room.rect as Rect2i).grow(margin).has_point(cell):
			return false
	return true


## Manor: neighbouring rooms share a thick wall, so an edge becomes a two-cell doorway straight
## through it where the rooms overlap; rooms that don't face each other get a corridor instead.
func _manor_doorway(a: int, b: int) -> void:
	var ra: Rect2i = _plan.rooms[a].rect
	var rb: Rect2i = _plan.rooms[b].rect
	var lo := maxi(ra.position.x, rb.position.x)
	var hi := mini(ra.end.x, rb.end.x)
	if hi - lo >= 4:
		var top := ra if ra.position.y < rb.position.y else rb
		var bottom := rb if top == ra else ra
		if bottom.position.y - top.end.y <= MANOR_WALL_MAX:
			var x := _rng.randi_range(lo + 1, hi - 3)
			_carve_line(Vector2i(x, top.end.y - 1), Vector2i(x, bottom.position.y))
			return
	lo = maxi(ra.position.y, rb.position.y)
	hi = mini(ra.end.y, rb.end.y)
	if hi - lo >= 4:
		var left := ra if ra.position.x < rb.position.x else rb
		var right := rb if left == ra else ra
		if right.position.x - left.end.x <= MANOR_WALL_MAX:
			var y := _rng.randi_range(lo + 1, hi - 3)
			_carve_line(Vector2i(left.end.x - 1, y), Vector2i(right.position.x, y))
			return
	_carve_corridor(_plan.rooms[a].center, _plan.rooms[b].center)


## Caverns: corridors and room edges are eaten away into organic caves, nooks are filled in and a
## few rock columns stand in the open. The Green Room and the vault keep their clean walls (doors
## and the secret wall depend on them).
func _erode_caverns() -> void:
	var keep: Array[Rect2i] = []
	for room in _plan.rooms:
		if room.role in ["green_room", "guild", "vault"] or (room.role == "stairs" and boss_floor):
			keep.append((room.rect as Rect2i).grow(2))
	var protected := func(c: Vector2i) -> bool:
		if c.x < 2 or c.y < 2 or c.x >= _w - 2 or c.y >= _h - 2:
			return true
		for r in keep:
			if r.has_point(c):
				return true
		return false
	for chance: float in CAVE_EROSION:
		var eat: Array[Vector2i] = []
		for y in _h:
			for x in _w:
				var c := Vector2i(x, y)
				if _cell_at(c) == VOID and _open_neighbours(c, false) > 0 and not protected.call(c) and _rng.randf() < chance:
					eat.append(c)
		for c in eat:
			_set_cell(c, FLOOR)
	var nooks: Array[Vector2i] = []
	for y in _h:
		for x in _w:
			var c := Vector2i(x, y)
			if _cell_at(c) == VOID and _open_neighbours(c, true) >= 5 and not protected.call(c):
				nooks.append(c)
	for c in nooks:
		_set_cell(c, FLOOR)
	for y in range(2, _h - 2):
		for x in range(2, _w - 2):
			var c := Vector2i(x, y)
			if _cell_at(c) == FLOOR and _open_neighbours(c, true) == 8 and _open_space(c, 1) and _rng.randf() < CAVE_COLUMNS:
				_set_cell(c, "O".unicode_at(0))


## Wilds: outdoor ground. The rooms are clearings and the corridors are paths; the ground then grows
## out from them in blobs, so the edges are ragged tree lines (walls drawn as hedges and woods) rather
## than room walls. Trees stand alone in the new ground (single wall cells, never touching another
## wall, so they never close a way off) and ponds (pits) sit only where every cell around them is new
## ground, so the rooms and paths that join everything stay whole. Safe rooms, the vault and a boss
## room keep their walls (their doors and cracked walls need them).
func _grow_wilds() -> void:
	var keep: Array[Rect2i] = []
	for room in _plan.rooms:
		if room.role in ["green_room", "guild", "vault"] or (room.role == "stairs" and boss_floor):
			keep.append((room.rect as Rect2i).grow(2))
	var protected := func(c: Vector2i) -> bool:
		if c.x < 3 or c.y < 3 or c.x >= _w - 3 or c.y >= _h - 3:
			return true
		for r in keep:
			if r.has_point(c):
				return true
		return false
	var grown := {}
	for chance: float in WILDS_GROWTH:
		var eat: Array[Vector2i] = []
		for y in _h:
			for x in _w:
				var c := Vector2i(x, y)
				if _cell_at(c) == VOID and _open_neighbours(c, false) > 0 and not protected.call(c) and _rng.randf() < chance:
					eat.append(c)
		for c in eat:
			_set_cell(c, FLOOR)
			grown[c] = true
	# Fill pockets so the tree line reads as a line, not a sieve.
	for y in _h:
		for x in _w:
			var c := Vector2i(x, y)
			if _cell_at(c) == VOID and _open_neighbours(c, true) >= 5 and not protected.call(c):
				_set_cell(c, FLOOR)
				grown[c] = true
	var deep := func(c: Vector2i, r: int) -> bool:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if not grown.has(c + Vector2i(dx, dy)) or _cell_at(c + Vector2i(dx, dy)) != FLOOR:
					return false
		return true
	# Open ground for buildings and grass: the grown land plus plain combat clearings.
	var ground := grown.duplicate()
	for room: Dictionary in _plan.rooms:
		if room.role != "combat" or room.get("hidden", false):
			continue
		var r: Rect2i = room.rect
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				if _cell_at(Vector2i(x, y)) == FLOOR:
					ground[Vector2i(x, y)] = true
	_build_huts(ground, grown)
	var cells: Array = grown.keys()
	cells.sort()
	var ponds := roundi(cells.size() * WILDS_PONDS_PER_100 / 100.0)
	var tries := 0
	while ponds > 0 and tries < 200 and not cells.is_empty():
		tries += 1
		var c: Vector2i = cells[_rng.randi_range(0, cells.size() - 1)]
		if not deep.call(c, 3):
			continue
		ponds -= 1
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				if absi(dx) + absi(dy) <= 2 + _rng.randi_range(0, 1) - 1 + (1 if absi(dx) < 2 and absi(dy) < 2 else 0):
					_set_cell(c + Vector2i(dx, dy), "~".unicode_at(0))
	for c: Vector2i in cells:
		if _cell_at(c) == FLOOR and _open_neighbours(c, true) == 8 and deep.call(c, 1):
			var roll := _rng.randf()
			# A kept garden (BiomeDefinition.tidy_trees, the Grounds): clipped topiary stands in rows on a
			# grid, not wherever it seeded itself (playtest 2026-12-16).
			if (_on_topiary_grid(c) if biome.tidy_trees else roll < WILDS_TREES):
				_set_cell(c, WALL)
	_sow_cover(ground)


## Topiary rows for tidy_trees: every TOPIARY_STEP cells along both axes (a lattice of avenues).
func _on_topiary_grid(c: Vector2i) -> bool:
	return posmod(c.x, TOPIARY_STEP) == 0 and posmod(c.y, TOPIARY_STEP) == 0


## Wilds: small buildings stand in the open ground between clearings (never in a room, so packs, the
## start and the stairs stay outside). Each is a one-cell wall ring with a two-cell door, set in open
## ground with two cells of grass all round so it never closes a path. Inside: a crate, no enemies
## (packs skip it). The roof (Roof) hides the inside until a player walks in. Own hashed RNG.
func _build_huts(ground: Dictionary, grown: Dictionary) -> void:
	if biome.buildings <= 0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:huts" % _rng.seed)
	var cells: Array = ground.keys()
	cells.sort()
	var tries := 0
	while _plan.buildings.size() < biome.buildings and tries < 80 and not cells.is_empty():
		tries += 1
		var size: Vector2i = HUT_SIZES[rng.randi_range(0, HUT_SIZES.size() - 1)]
		var at: Vector2i = cells[rng.randi_range(0, cells.size() - 1)]
		var inside := Rect2i(at, size)
		var ring := inside.grow(1)
		var fits := true
		var area := ring.grow(2)
		for y in range(area.position.y, area.end.y):
			for x in range(area.position.x, area.end.x):
				var c := Vector2i(x, y)
				if not ground.has(c) or _cell_at(c) != FLOOR or _occupied.has(c):
					fits = false
					break
			if not fits:
				break
		if not fits:
			continue
		var walls: Array[Vector2i] = []
		for y in range(ring.position.y, ring.end.y):
			for x in range(ring.position.x, ring.end.x):
				var c := Vector2i(x, y)
				if not inside.has_point(c):
					walls.append(c)
		# The door: two cells in the middle of a long side, or one in a short side.
		var side := rng.randi_range(0, 3)
		var horizontal := side < 2
		var span := size.x if horizontal else size.y
		var wide := 2 if span >= 4 else 1
		var along := (span - wide) / 2
		var door: Array[Vector2i] = []
		for i in wide:
			match side:
				0: door.append(Vector2i(inside.position.x + along + i, ring.position.y))
				1: door.append(Vector2i(inside.position.x + along + i, ring.end.y - 1))
				2: door.append(Vector2i(ring.position.x, inside.position.y + along + i))
				_: door.append(Vector2i(ring.end.x - 1, inside.position.y + along + i))
		for c in walls:
			if not door.has(c):
				_set_cell(c, WALL)
		for c in door:
			walls.erase(c)
		# Nothing grows against it: no trees, ponds or grass round the walls and the door.
		for y in range(area.position.y, area.end.y):
			for x in range(area.position.x, area.end.x):
				grown.erase(Vector2i(x, y))
				ground.erase(Vector2i(x, y))
		var crate := Vector2i(inside.position.x + rng.randi_range(0, size.x - 1), inside.position.y + rng.randi_range(0, size.y - 1))
		_add_prop(&"crate", crate)
		for y in range(ring.position.y, ring.end.y):
			for x in range(ring.position.x, ring.end.x):
				_occupied[Vector2i(x, y)] = true
		_plan.buildings.append({"rect": inside, "walls": walls, "door": door})


## Wilds: clumps of tall grass (soft cover) in the open ground, never on a room's floor (start,
## stairs, safe rooms and packs' clearings stay clear) or against a building. Own hashed RNG.
func _sow_cover(ground: Dictionary) -> void:
	if biome.soft_cover <= 0.0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:grass" % _rng.seed)
	var cells: Array = ground.keys()
	cells.sort()
	var clumps := roundi(cells.size() * biome.soft_cover / 100.0)
	var taken := {}
	var tries := 0
	while clumps > 0 and tries < clumps * 6 + 20 and not cells.is_empty():
		tries += 1
		var c: Vector2i = cells[rng.randi_range(0, cells.size() - 1)]
		if taken.has(c) or _cell_at(c) != FLOOR:
			continue
		clumps -= 1
		var r := rng.randi_range(1, 2)
		for dy in range(-r, r + 1):
			for dx in range(-r - 1, r + 2):
				var g := c + Vector2i(dx, dy)
				if absf(dx) * 0.75 + absf(dy) > r + rng.randf() * 0.6:
					continue
				if ground.has(g) and _cell_at(g) == FLOOR and not _occupied.has(g) and not taken.has(g):
					taken[g] = true
	var out: Array = taken.keys()
	out.sort()
	for g: Vector2i in out:
		_plan.cover.append(g)

## Dungeon floors: rooms lose their rectangle. Corners are cut at an angle, short stretches of wall
## step in, and alcoves bulge out into the rock. Only plain floor in the room's outer band changes
## (never a marker, the start, the stairs or a corridor mouth), a room that would split into pieces
## is put back as it was, and the Green Room, Guild Hall and vault get no alcoves (their openings
## become doors and cracked walls). Uses its own hashed RNG so the rest of the floor doesn't shift.
func _roughen_rooms() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:rough" % _rng.seed)
	for i in _plan.rooms.size():
		var room: Dictionary = _plan.rooms[i]
		var rect: Rect2i = room.rect
		if mini(rect.size.x, rect.size.y) < MIN_ROOM:
			continue
		var keep := {}
		for cells: Array in (_markers[i] as Dictionary).values():
			for c: Vector2i in cells:
				keep[c] = true
		for c: Vector2i in [_plan.start_cell, _plan.stairs_cell, _plan.terminal_cell, _plan.guild_cell]:
			keep[c] = true
		var before := _floor_components(rect)
		var cut: Array[Vector2i] = []
		var try_cut := func(c: Vector2i) -> void:
			if rect.has_point(c) and _cell_at(c) == FLOOR and not keep.has(c) and not _occupied.has(c) \
					and not _touches_outside(c, rect) and not cut.has(c):
				cut.append(c)
		# Shaped corners: a 45-degree cut, a rounded one, or a long slope (2:1 either way). The walls
		# draw the steps as straight slopes and curves (WallOutline).
		var biggest := clampi(mini(rect.size.x, rect.size.y) / 4, 1, ROUGH_CORNER_MAX)
		var round_max := clampi(mini(rect.size.x, rect.size.y) / 3, 2, ROUGH_ROUND_MAX)
		for corner: Vector2i in [rect.position, Vector2i(rect.end.x - 1, rect.position.y),
				Vector2i(rect.position.x, rect.end.y - 1), rect.end - Vector2i.ONE]:
			if rng.randf() >= ROUGH_CORNER_CHANCE:
				continue
			var dir := Vector2i(1 if corner.x == rect.position.x else -1, 1 if corner.y == rect.position.y else -1)
			for c in corner_cut(rng.randi_range(0, 3), rng.randi_range(1, biggest), round_max, rng):
				try_cut.call(corner + Vector2i(c.x * dir.x, c.y * dir.y))
		# Wall stepping in along a side.
		for side in 4:
			if rng.randf() >= ROUGH_NOTCH_CHANCE:
				continue
			var along := rect.size.x if side < 2 else rect.size.y
			var length := rng.randi_range(2, 3)
			if along < length + 6:
				continue
			var start := rng.randi_range(3, along - 3 - length)
			var depth := 2 if mini(rect.size.x, rect.size.y) >= 12 and rng.randf() < 0.3 else 1
			for n in length:
				for d in depth:
					try_cut.call(_side_cell(rect, side, start + n, d))
		for c in cut:
			_set_cell(c, VOID)
		if _floor_components(rect) > before:
			for c in cut:
				_set_cell(c, FLOOR)
		# Alcoves bulging outward, clear of everything else.
		if room.role in ["green_room", "guild", "vault"]:
			continue
		for side in 4:
			if rng.randf() >= ROUGH_ALCOVE_CHANCE:
				continue
			var along := rect.size.x if side < 2 else rect.size.y
			var length := rng.randi_range(2, 4)
			if along < length + 4:
				continue
			var start := rng.randi_range(2, along - 2 - length)
			var depth := rng.randi_range(1, 2)
			var cells: Array[Vector2i] = []
			var ok := true
			for n in length:
				if _cell_at(_side_cell(rect, side, start + n, 0)) != FLOOR:
					ok = false
				for d in depth:
					cells.append(_side_cell(rect, side, start + n, -1 - d))
			for n in range(-2, length + 2):
				for d in depth + 2:
					var c := _side_cell(rect, side, start + n, -1 - d)
					if c.x < 2 or c.y < 2 or c.x >= _w - 2 or c.y >= _h - 2 or _cell_at(c) != VOID:
						ok = false
			if ok:
				for c in cells:
					_set_cell(c, FLOOR)


## Cells (offsets from the corner, pointing into the room) cut away by a corner shape: 0 a 45-degree
## chamfer of k cells, 1 a quarter circle of radius 2..round_max, 2 and 3 a slope two cells along one
## side for each cell along the other.
static func corner_cut(shape: int, k: int, round_max: int, rng: RandomNumberGenerator) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	match shape:
		1:
			var r := rng.randi_range(2, round_max)
			var c := r - 0.5
			for dy in r:
				for dx in r:
					if Vector2(dx - c, dy - c).length() > r - 0.5:
						cells.append(Vector2i(dx, dy))
		2, 3:
			var reach := k * 2 + 1
			for dy in reach:
				for dx in reach:
					var a := dx if shape == 2 else dy
					var b := dy if shape == 2 else dx
					if a + 2 * b < reach:
						cells.append(Vector2i(dx, dy))
		_:
			for dy in k:
				for dx in k - dy:
					cells.append(Vector2i(dx, dy))
	return cells

## A cell `inset` steps in from one side of a rect (side 0 top, 1 bottom, 2 left, 3 right), `along`
## cells from that side's start; a negative inset is outside the rect.
func _side_cell(rect: Rect2i, side: int, along: int, inset: int) -> Vector2i:
	match side:
		0: return Vector2i(rect.position.x + along, rect.position.y + inset)
		1: return Vector2i(rect.position.x + along, rect.end.y - 1 - inset)
		2: return Vector2i(rect.position.x + inset, rect.position.y + along)
	return Vector2i(rect.end.x - 1 - inset, rect.position.y + along)


## True when any neighbour outside the rect is open (a corridor mouth or a corridor alongside).
func _touches_outside(cell: Vector2i, rect: Rect2i) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var n := cell + Vector2i(dx, dy)
			if not rect.has_point(n) and _cell_at(n) != VOID:
				return true
	return false


## 4-connected pieces of floor inside a rect.
func _floor_components(rect: Rect2i) -> int:
	var seen := {}
	var pieces := 0
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var c := Vector2i(x, y)
			if _cell_at(c) != FLOOR or seen.has(c):
				continue
			pieces += 1
			var stack: Array[Vector2i] = [c]
			seen[c] = true
			while not stack.is_empty():
				var p: Vector2i = stack.pop_back()
				for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var q := p + d
					if rect.has_point(q) and _cell_at(q) == FLOOR and not seen.has(q):
						seen[q] = true
						stack.append(q)
	return pieces


## Floor neighbours (4-way, or all 8 with `diagonal`).
func _open_neighbours(cell: Vector2i, diagonal: bool) -> int:
	var n := 0
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if (dx == 0 and dy == 0) or (not diagonal and dx != 0 and dy != 0):
				continue
			if _cell_at(cell + Vector2i(dx, dy)) == FLOOR:
				n += 1
	return n


# --- Corridors and walls ---

func _carve_corridor(a: Vector2i, b: Vector2i) -> void:
	var corner := Vector2i(b.x, a.y) if _rng.randf() < 0.5 else Vector2i(a.x, b.y)
	_carve_line(a, corner)
	_carve_line(corner, b)


## Corridors are two cells wide and only replace void, so prefab interiors stay intact; because
## every prefab's outer ring is floor, a corridor reaching a room is always connected to it.
func _carve_line(from: Vector2i, to: Vector2i) -> void:
	var step := (to - from).sign()
	var c := from
	while true:
		for dy in 2:
			for dx in 2:
				var p := c + Vector2i(dx, dy)
				if p.x >= 1 and p.y >= 1 and p.x < _w - 1 and p.y < _h - 1 and _cell_at(p) == VOID:
					_set_cell(p, FLOOR)
		if c == to:
			break
		c += step



# --- Rivers ---

## The Sewers' rivers: a RIVER_WIDTH channel of pit cells from one edge of the map to the other,
## bending as it goes, with a RIVER_BANK-wide walkway on each bank (so the banks link everything on that
## side) and no other sludge left touching it: a room's own channel cut in half by the river left notches
## of floor that looked like a way over and weren't.
## Bridges go where the old routes crossed it, at least RIVER_BRIDGES_MIN. Protected rooms (start,
## stairs/boss, vault, Green Room, guild) are never touched; if no line misses them, there is no river.
## Own RNG stream, so other sets' floors are unchanged.
func _run_rivers() -> void:
	if biome.rivers <= 0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:river" % _rng.seed)
	for n in biome.rivers:
		for attempt in RIVER_TRIES:
			if _try_river(rng):
				break


func _try_river(rng: RandomNumberGenerator) -> bool:
	var along_x := rng.randf() < 0.5
	var length := _w if along_x else _h
	var span := _h if along_x else _w
	if span < RIVER_WIDTH + 10 or length < 12:
		return false
	var at := func(u: int, v: int) -> Vector2i:
		return Vector2i(u, v) if along_x else Vector2i(v, u)
	var guard := {}
	for room: Dictionary in _plan.rooms:
		if room.role == "combat":
			continue
		var r: Rect2i = (room.rect as Rect2i).grow(RIVER_MARGIN)
		for y in range(r.position.y, r.end.y):
			for x in range(r.position.x, r.end.x):
				guard[Vector2i(x, y)] = true
	for c: Vector2i in [_plan.start_cell, _plan.stairs_cell, _plan.terminal_cell, _plan.guild_cell]:
		for dy in range(-RIVER_MARGIN, RIVER_MARGIN + 1):
			for dx in range(-RIVER_MARGIN, RIVER_MARGIN + 1):
				guard[c + Vector2i(dx, dy)] = true
	# The course: v (the channel's first row) for each u along the flow.
	var lo := RIVER_BANK + 2
	var hi := span - RIVER_WIDTH - RIVER_BANK - 3
	var v := rng.randi_range(lo + 2, hi - 2)
	var course := PackedInt32Array()
	var straight := 0
	for u in length:
		straight += 1
		if straight > RIVER_REACH and rng.randf() < RIVER_BEND:
			v = clampi(v + (1 if rng.randf() < 0.5 else -1), lo, hi)
			straight = 1
		course.append(v)
	# Reject a course through a protected room (with its margin).
	for u in range(1, length - 1):
		for k in range(-RIVER_BANK, RIVER_WIDTH + RIVER_BANK):
			if guard.has(at.call(u, course[u] + k)):
				return false
	var before := _cells.duplicate()
	# Where the old floor crossed (walkable on both banks before): bridge candidates.
	var crossings: Array[int] = []
	for u in range(2, length - 3):
		var near := _walkable_byte(_cell_at(at.call(u, course[u] - 1)))
		var far := _walkable_byte(_cell_at(at.call(u, course[u] + RIVER_WIDTH)))
		if near and far and _runs_straight(course, u):
			crossings.append(u)
	# A room the river runs through has its own sludge filled in first.
	for room: Dictionary in _plan.rooms:
		var r: Rect2i = room.rect
		for u in range(1, length - 1):
			if r.has_point(at.call(u, course[u] - RIVER_BANK - 1)) or r.has_point(at.call(u, course[u] + RIVER_WIDTH + RIVER_BANK)):
				_fill_pits(r)
				break
	# Then the walkways, and the channel through them. At a bend both columns get both widths, so the
	# walkway keeps its width round the corner.
	for u in range(1, length - 1):
		var near := mini(course[u], course[u - 1] if u > 1 else course[u])
		var far := maxi(course[u], course[u - 1] if u > 1 else course[u])
		if u < length - 2:
			near = mini(near, course[u + 1])
			far = maxi(far, course[u + 1])
		for w in range(near - RIVER_BANK, far + RIVER_WIDTH + RIVER_BANK):
			_set_cell(at.call(u, w), FLOOR)
	for u in range(1, length - 1):
		for k in RIVER_WIDTH:
			_set_cell(at.call(u, course[u] + k), PIT)
	# Bridges: the middle of each run of crossings, spaced out; then even gaps up to the minimum.
	var picks: Array[int] = []
	var run: Array[int] = []
	for i in crossings.size() + 1:
		if i < crossings.size() and (run.is_empty() or crossings[i] == run[-1] + 1):
			run.append(crossings[i])
			continue
		if not run.is_empty():
			picks.append(run[run.size() / 2])
		run.clear()
		if i < crossings.size():
			run.append(crossings[i])
	var bridges: Array[int] = []
	for u in picks:
		if _far_from(u, bridges, RIVER_BRIDGE_GAP) and bridges.size() < RIVER_BRIDGES_MAX:
			bridges.append(u)
	var step := 1
	while bridges.size() < RIVER_BRIDGES_MIN and step < length:
		for i in RIVER_BRIDGES_MIN:
			var u := clampi(roundi(length * (i + 1) / float(RIVER_BRIDGES_MIN + 1)) + (step / 2) * (1 if step % 2 == 0 else -1), length / 5, length * 4 / 5)
			if bridges.size() < RIVER_BRIDGES_MIN and _runs_straight(course, u) and _far_from(u, bridges, RIVER_BRIDGE_GAP):
				bridges.append(u)
		step += 1
	var built: Array[Dictionary] = []
	for u in bridges:
		var deck: Array[Vector2i] = []
		for du in 2:
			for k in RIVER_WIDTH:
				var c: Vector2i = at.call(u + du, course[u] + k)
				_set_cell(c, FLOOR)
				_occupied[c] = true
				deck.append(c)
		built.append({"cells": deck, "across": Vector2i(0, 1) if along_x else Vector2i(1, 0)})
	# Every room must still be reachable, and the river mustn't sit on a room's markers.
	if not _river_keeps_rooms_linked():
		_cells = before
		for b in built:
			for c: Vector2i in b.cells:
				_occupied.erase(c)
		return false
	for markers: Dictionary in _markers:
		for kind: String in markers:
			var kept: Array = []
			for c: Vector2i in markers[kind]:
				if _cell_at(c) != PIT:
					kept.append(c)
			markers[kind] = kept
	_plan.bridges.append_array(built)
	var water: Array[Vector2i] = []
	for u in range(1, length - 1):
		for k in RIVER_WIDTH:
			var c: Vector2i = at.call(u, course[u] + k)
			if _cell_at(c) == PIT:
				water.append(c)
			for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				if _cell_at(c) == PIT and _cell_at(c + d) == FLOOR:
					_riverside[c + d] = true
	_plan.rivers.append({"cells": water, "flow": Vector2i(1, 0) if along_x else Vector2i(0, 1)})
	return true


func _fill_pits(rect: Rect2i) -> void:
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if _cell_at(Vector2i(x, y)) == PIT:
				_set_cell(Vector2i(x, y), FLOOR)


## No bend at or right beside a bridge over columns u and u + 1.
func _runs_straight(course: PackedInt32Array, u: int) -> bool:
	for k in [-1, 1, 2]:
		if course[clampi(u + k, 0, course.size() - 1)] != course[u]:
			return false
	return true


func _far_from(u: int, others: Array[int], gap: int) -> bool:
	for o in others:
		if absi(o - u) < gap:
			return false
	return true


func _walkable_byte(v: int) -> bool:
	return v != VOID and v != WALL and v != PIT and v != "O".unicode_at(0) and v != "#".unicode_at(0)


## Flood from the start over open cells: every room centre's room keeps at least one reachable cell.
func _river_keeps_rooms_linked() -> bool:
	var seen := {_plan.start_cell: true}
	var stack: Array[Vector2i] = [_plan.start_cell]
	while not stack.is_empty():
		var c: Vector2i = stack.pop_back()
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := c + d
			if not seen.has(n) and _walkable_byte(_cell_at(n)):
				seen[n] = true
				stack.append(n)
	for y in _h:
		for x in _w:
			var c := Vector2i(x, y)
			if _walkable_byte(_cell_at(c)) and not seen.has(c):
				return false
	return true


func _wrap_walls() -> void:
	var walls: Array[Vector2i] = []
	for y in _h:
		for x in _w:
			var cell := Vector2i(x, y)
			if _cell_at(cell) == VOID and _touches_open(cell):
				walls.append(cell)
	for cell in walls:
		_set_cell(cell, WALL)


func _touches_open(cell: Vector2i) -> bool:
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var v := _cell_at(cell + Vector2i(dx, dy))
			if v != VOID and v != WALL:
				return true
	return false


# --- Doors and secrets ---

## Floor runs in the ring of cells just outside a room's rect: the room's openings (corridor mouths).
func _openings(rect: Rect2i) -> Array[Array]:
	var sides: Array[Array] = [[], [], [], []]
	for x in range(rect.position.x, rect.end.x):
		sides[0].append(Vector2i(x, rect.position.y - 1))
		sides[1].append(Vector2i(x, rect.end.y))
	for y in range(rect.position.y, rect.end.y):
		sides[2].append(Vector2i(rect.position.x - 1, y))
		sides[3].append(Vector2i(rect.end.x, y))
	var runs: Array[Array] = []
	for side in sides:
		var run: Array[Vector2i] = []
		for c: Vector2i in side:
			if _cell_at(c) == FLOOR:
				run.append(c)
			elif not run.is_empty():
				runs.append(run)
				run = []
		if not run.is_empty():
			runs.append(run)
	return runs


## The Green Room gets a door in every corridor mouth (doors block sight, and enemies can't pass
## them). A corridor that merely grazes the room along a side is walled off on that side instead.
func _add_green_room_doors() -> void:
	for room: int in [_plan.green_room, _plan.guild_room]:
		if room < 0:
			continue
		for run in _openings(_plan.rooms[room].rect):
			var is_door := run.size() <= DOOR_MAX_WIDTH
			for c: Vector2i in run:
				_set_cell(c, DOOR if is_door else WALL)
			if is_door:
				_plan.doors.append(run.duplicate())


## Boss floors: every corridor mouth of the arena becomes a gate (plan.boss_gates); a long side
## opening (a corridor grazing the room) is walled off, or cut down to a gateway if there's nothing else.
func _gate_boss_arena() -> void:
	if not boss_floor or biome.boss == null:
		return
	var room := _plan.room_at(_plan.stairs_cell)
	if room < 0:
		return
	_plan.boss_arena = _plan.rooms[room].rect
	var runs := _openings(_plan.boss_arena)
	var gated: Array[Array] = []
	for run in runs:
		if run.size() <= BOSS_GATE_MAX:
			gated.append(run)
	if gated.is_empty() and not runs.is_empty():
		gated.append(_gateway(runs))
	for run in runs:
		for c: Vector2i in run:
			if not gated.any(func(gate: Array) -> bool: return gate.has(c)):
				_set_cell(c, WALL)
	for run in gated:
		_plan.boss_gates.append(run.duplicate())


## An arena open along whole sides (open plans) gets one gateway, BOSS_GATE_WIDTH wide: in the side nearest
## the start, as near its middle as there is clear floor on both sides of it.
func _gateway(runs: Array) -> Array:
	var best: Array = runs[0]
	var best_score := INF
	for run: Array in runs:
		var middle: Vector2i = run[run.size() / 2]
		var along: Vector2i = run[1] - run[0]
		var out := Vector2i(along.y, along.x)
		for i in run.size() - BOSS_GATE_WIDTH + 1:
			var gate := run.slice(i, i + BOSS_GATE_WIDTH)
			if not gate.all(func(c: Vector2i) -> bool: return _cell_at(c + out) == FLOOR and _cell_at(c - out) == FLOOR):
				continue
			var score := _cell_distance(middle, _plan.start_cell) + _cell_distance(gate[BOSS_GATE_WIDTH / 2], middle) * 100.0
			if score < best_score:
				best_score = score
				best = gate
	return best


## Picks the exit's look and stands it in a wall: the nearest cell of the stairs room with a back wall behind it, a
## straight run wide enough for the doorway if there is one (gates and exits belong in walls, not in the middle of
## the floor: Matt, 2027-01-01). Out in the open, with no such wall, it gets a piece of wall of its own.
func _pick_exit() -> void:
	var styles := biome.exit_styles
	if styles.is_empty():
		return
	var s := _plan.stairs_cell
	_plan.exit_style = styles[absi(s.x * 7 + s.y * 13 + _plan.depth) % styles.size()]
	var room := _plan.room_at(s)
	var best := NO_CELL
	var best_wall := NO_CELL
	var best_score := INF
	var rect: Rect2i = _plan.rooms[room].rect if room >= 0 else Rect2i(s - Vector2i(4, 4), Vector2i(9, 9))
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var c := Vector2i(x, y)
			if _cell_at(c) != FLOOR or _occupied.has(c) or c == _plan.start_cell or _near_boss_gate(c):
				continue
			for back: Vector2i in [Vector2i(0, -1), Vector2i(-1, 0)]:
				# Wall behind, open floor in front and to both sides, so the door never plugs a gap.
				var side := Vector2i(back.y, back.x)
				if _cell_at(c + back) != WALL or _cell_at(c - back) != FLOOR \
						or _cell_at(c + side) != FLOOR or _cell_at(c - side) != FLOOR:
					continue
				var score := _cell_distance(c, s)
				for i in EXIT_WIDTH:
					if _cell_at(c + side * (i - EXIT_WIDTH / 2) + back) != WALL:
						score += EXIT_NARROW_WALL
				# A wall close in front of it would hide it, and whoever stands there.
				for i in range(2, 5):
					if _cell_at(c - back * i) != FLOOR:
						score += 3.0
				if score < best_score:
					best_score = score
					best = c
					best_wall = c + back
	if best_score >= EXIT_NARROW_WALL:
		for size in EXIT_WALLS:
			var own := _raise_exit_wall(rect, s, size)
			if own != NO_CELL:
				best = own
				best_wall = own + Vector2i(0, -1)
				break
	if best == NO_CELL:
		if _plan.exit_style == "door":
			_plan.exit_style = "stairs"
		return
	_plan.stairs_cell = best
	_plan.door_wall = best_wall


## Builds a stretch of wall for the exit to stand in, as near `to` as it fits without shutting any floor off from the
## rest, and returns the cell in front of its middle (NO_CELL if there's no room). Set dressing and crates that were
## meant for the ground it takes give way, so it goes where there are fewest of them.
func _raise_exit_wall(rect: Rect2i, to: Vector2i, size: Vector2i) -> Vector2i:
	var wanted := {}
	for markers: Dictionary in _markers:
		for cells: Array in markers.values():
			for c: Vector2i in cells:
				wanted[c] = true
	var best := NO_CELL
	var best_score := INF
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var c := Vector2i(x, y)
			var score := _cell_distance(c, to)
			if _cell_at(c) != FLOOR or score >= best_score or _near_boss_gate(c):
				continue
			for g in _exit_ground(c, size):
				var ok := _cell_at(g) == FLOOR or (g.y < c.y and _cell_at(g) == WALL)
				if not ok or _occupied.has(g) or _riverside.has(g) or g == _plan.start_cell:
					score = INF
					break
				if wanted.has(g):
					score += 0.6
			for i in range(2, 5):
				if _cell_at(c + Vector2i(0, i)) != FLOOR:
					score += 3.0
			if score < best_score and not _wall_would_cut(c, size):
				best_score = score
				best = c
	if best == NO_CELL:
		return best
	for g in _exit_ground(best, size):
		if g.y < best.y:
			_set_cell(g, WALL)
		for markers: Dictionary in _markers:
			for cells: Array in markers.values():
				cells.erase(g)
	return best


## The cells an exit's own wall takes up, and the floor before the doorway that has to be clear.
func _exit_ground(cell: Vector2i, size: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for j in size.y:
		for i in size.x:
			out.append(cell + Vector2i(i - size.x / 2, -1 - j))
	for j in 2:
		for i in range(-1, 2):
			out.append(cell + Vector2i(i, j))
	return out


## Whether an exit's own wall at `cell` would leave two bits of the floor round it with no short way between them.
func _wall_would_cut(cell: Vector2i, size: Vector2i) -> bool:
	var area := Rect2i(cell - size / 2, Vector2i.ONE).grow(size.x)
	var wall := {}
	for g in _exit_ground(cell, size):
		if g.y < cell.y:
			wall[g] = true
	var open := {}
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			var c := Vector2i(x, y)
			if _cell_at(c) == FLOOR or _cell_at(c) == DOOR:
				open[c] = true
	var before := _pieces(open)
	for c: Vector2i in wall:
		open.erase(c)
	return _pieces(open) > before


func _pieces(open: Dictionary) -> int:
	var left := open.duplicate()
	var count := 0
	while not left.is_empty():
		count += 1
		var stack: Array[Vector2i] = [left.keys()[0]]
		left.erase(stack[0])
		while not stack.is_empty():
			var c: Vector2i = stack.pop_back()
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if left.erase(c + d):
					stack.append(c + d)
	return count


func _near_boss_gate(cell: Vector2i) -> bool:
	for gate: Array in _plan.boss_gates:
		for c: Vector2i in gate:
			if _cell_distance(c, cell) < 4.0:
				return true
	return false


## Sometimes the vault is a hidden room: when it's a dead end with a single corridor mouth, that
## mouth becomes a cracked (destructible) wall. Hidden vaults get no guards and extra crates.
func _hide_vault(adjacency: Array[PackedInt32Array]) -> void:
	if _rng.randf() >= biome.secret_room_chance:
		return
	for i in _plan.rooms.size():
		if _plan.rooms[i].role != "vault" or adjacency[i].size() != 1:
			continue
		var runs := _openings(_plan.rooms[i].rect)
		if runs.size() != 1 or runs[0].size() > DOOR_MAX_WIDTH:
			return
		for c: Vector2i in runs[0]:
			_set_cell(c, SECRET)
		_plan.secrets.append(runs[0].duplicate())
		_plan.rooms[i].hidden = true
		return


# --- Props and encounters ---

func _place_props(depth: int) -> void:
	for row in _furniture_rows:
		var cells: Array = row.cells
		if cells.all(_snug_fits if row.get("snug", false) else _furniture_fits):
			for i in cells.size():
				_add_prop(row.kinds[i], cells[i], row.get("facing", Vector2i.ZERO))
	for i in _plan.rooms.size():
		var m: Dictionary = _markers[i]
		for c: Vector2i in m.b:
			if _rng.randf() < biome.crate_marker_chance:
				# Hashed, so which crates are barrels never shifts the rest of the floor.
				if biome.barrel != &"" and not _plan.rooms[i].role in ["start", "vault"] \
						and absi(hash("barrel:%d:%d:%s" % [_plan.floor_seed, _plan.depth, c])) % 1000 < biome.barrel_chance * 1000.0:
					_add_dressing(biome.barrel, c)
				else:
					_add_prop(&"crate", c)
		for c: Vector2i in m.c:
			_add_prop(&"chest", c)
		for c: Vector2i in m.t:
			if _rng.randf() < biome.trap_marker_chance:
				_add_prop(&"trap", c)
		# After the crates, and only where the room (roughened, eroded or grown since) still leaves a way round.
		for c: Vector2i in m.dressing:
			if _dressing_fits(c, {}):
				_add_dressing(_dressing[c], c)
		var room: Dictionary = _plan.rooms[i]
		if room.get("hidden", false):
			for n in HIDDEN_ROOM_CRATES:
				var c := _random_room_cell(i, false)
				if c != NO_CELL:
					_add_prop(&"crate", c)
		if room.prefab == &"procedural" and room.role == "combat":
			for n in mini(2, int(depth * biome.traps_per_depth)):
				var c := _random_room_cell(i, true)
				if c != NO_CELL:
					_add_prop(&"trap", c)


## Furniture goes on clear floor (all eight neighbours floor too) outside meeting rooms, the start,
## stairs and Green Room, and off prefab markers.
func _furniture_fits(cell: Vector2i) -> bool:
	if _occupied.has(cell) or _cell_distance(cell, _plan.start_cell) < 4.0 or _cell_distance(cell, _plan.stairs_cell) < 3.0:
		return false
	for r in _walled_rects:
		if r.has_point(cell):
			return false
	var room := _plan.room_at(cell)
	if room >= 0:
		if _plan.rooms[room].role != "combat":
			return false
		for cells: Array in (_markers[room] as Dictionary).values():
			if cells.has(cell):
				return false
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if _cell_at(cell + Vector2i(dx, dy)) != FLOOR:
				return false
	return true


## Cubicle desks sit against their partitions, so only the cell itself has to be free floor.
func _snug_fits(cell: Vector2i) -> bool:
	if _occupied.has(cell) or _cell_at(cell) != FLOOR:
		return false
	return _cell_distance(cell, _plan.start_cell) >= 4.0 and _cell_distance(cell, _plan.stairs_cell) >= 3.0


## A piece of set dressing (RoomPrefab.dressing, BiomeDefinition.themes). An entry that says which way it looks
## (RoomPrefab.look_of) looks that way. Otherwise sprites face down-left, and one with its back to a left-hand
## wall is mirrored to face down-right.
func _add_dressing(entry: String, cell: Vector2i) -> void:
	var before := _plan.props.size()
	_add_prop(&"dressing", cell)
	if _plan.props.size() == before:
		return
	var look := RoomPrefab.look_of(entry)
	_plan.props[before]["skin"] = look.skin
	_plan.props[before]["flip"] = look.flip if look.faced else _cell_at(cell + Vector2i.LEFT) == WALL and _cell_at(cell + Vector2i.UP) != WALL


## `facing` (a grid direction, or zero) is which way a prop with a front looks: a desk's monitor.
func _add_prop(kind: StringName, cell: Vector2i, facing := Vector2i.ZERO) -> void:
	if _occupied.has(cell) or _riverside.has(cell) or cell == _plan.start_cell or cell == _plan.stairs_cell or _cell_at(cell) != FLOOR:
		return
	if kind == &"trap" and _cell_distance(cell, _plan.start_cell) < 4.0:
		return
	_occupied[cell] = true
	var prop := {"kind": kind, "cell": cell}
	if facing != Vector2i.ZERO:
		prop["facing"] = facing
	_plan.props.append(prop)


func _place_boss() -> void:
	if not boss_floor or biome.boss == null:
		return
	var room := _plan.room_at(_plan.stairs_cell)
	var rect: Rect2i = _plan.rooms[room].rect
	var best := NO_CELL
	var best_score := INF
	for y in range(rect.position.y + 1, rect.end.y - 1):
		for x in range(rect.position.x + 1, rect.end.x - 1):
			var c := Vector2i(x, y)
			if _cell_at(c) != FLOOR or _occupied.has(c) or c == _plan.stairs_cell:
				continue
			# Between the exit and the contestants, out on the floor rather than along the exit's wall.
			var score := absf(_cell_distance(c, _plan.stairs_cell) - 3.5) + 0.3 * _cell_distance(c, rect.get_center())
			if score < best_score:
				best_score = score
				best = c
	if best != NO_CELL:
		_occupied[best] = true
		_plan.boss = {"kind": biome.boss.id, "cell": best, "finale": finale}


func _populate(depth: int) -> void:
	_plan.budget = biome.budget(depth)
	if org:
		_plan.budget = roundi(_plan.budget * org.budget_mult * size_mult * size_mult)
	if boss_floor:
		_plan.budget = roundi(_plan.budget * biome.boss_floor_budget)
	var remaining := _plan.budget
	var order: Array[int] = []
	var others: Array[int] = []
	for i in _plan.rooms.size():
		match _plan.rooms[i].role:
			"stairs":
				if not boss_floor:
					order.append(i)
			"vault":
				if not _plan.rooms[i].get("hidden", false):
					order.append(i)
			"combat":
				others.append(i)
	for i in range(others.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var t := others[i]
		others[i] = others[j]
		others[j] = t
	order.append_array(others)
	var pack_id := 0
	for pass_index in 2:
		for r in order:
			var rect: Rect2i = _plan.rooms[r].rect
			if pass_index == 1 and rect.get_area() < BIG_ROOM_AREA:
				continue
			var pack := _pick_pack(remaining, depth)
			if pack.is_empty():
				break
			var anchor := _pick_anchor(r)
			if anchor == NO_CELL:
				continue
			var enemies := _place_members(pack, anchor)
			if enemies.is_empty():
				continue
			for e: Dictionary in enemies:
				remaining -= biome.enemy_cost(e.kind)
			# Hashed, not drawn from _rng, so levels never shift the rest of the floor.
			var level := EnemyLevel.roll(depth, hash("%d:%d" % [_rng.seed, pack_id]))
			_plan.packs.append({"id": pack_id, "room": r, "anchor": anchor, "enemies": enemies, "level": level})
			pack_id += 1
	_plan.budget_spent = _plan.budget - remaining


func _pick_pack(remaining: int, depth: int) -> Dictionary:
	var options: Array[Dictionary] = []
	var total := 0.0
	for pack in biome.packs:
		if int(pack.get("min_depth", 1)) <= depth and biome.pack_cost(pack) <= remaining:
			options.append(pack)
			total += float(pack.get("weight", 1.0))
	if options.is_empty():
		return {}
	var roll := _rng.randf() * total
	for pack in options:
		roll -= float(pack.get("weight", 1.0))
		if roll <= 0.0:
			return pack
	return options[options.size() - 1]


func _pick_anchor(room: int) -> Vector2i:
	var markers: Array = _markers[room].e
	while not markers.is_empty():
		var c: Vector2i = markers.pop_front()
		if not _occupied.has(c) and _cell_distance(c, _plan.start_cell) >= biome.safe_radius:
			return c
	for attempt in 30:
		var c := _random_room_cell(room, false)
		if c != NO_CELL and _cell_distance(c, _plan.start_cell) >= biome.safe_radius:
			return c
	return NO_CELL


## Members fill the floor cells nearest the anchor: cheap melee first, ranged on the outside.
func _place_members(pack: Dictionary, anchor: Vector2i) -> Array[Dictionary]:
	var cells: Array[Vector2i] = []
	for dy in range(-PACK_SPREAD, PACK_SPREAD + 1):
		for dx in range(-PACK_SPREAD, PACK_SPREAD + 1):
			var c := anchor + Vector2i(dx, dy)
			if _cell_at(c) == FLOOR and not _occupied.has(c) and c != _plan.stairs_cell:
				cells.append(c)
	cells.sort_custom(func(p: Vector2i, q: Vector2i) -> bool:
		var dp := (p - anchor).length_squared()
		var dq := (q - anchor).length_squared()
		return dp < dq or (dp == dq and (p.y < q.y or (p.y == q.y and p.x < q.x))))
	var kinds: Array = (pack.enemies as Dictionary).keys()
	kinds.sort_custom(func(a: StringName, b: StringName) -> bool:
		var ca := biome.enemy_cost(a)
		var cb := biome.enemy_cost(b)
		return ca < cb or (ca == cb and String(a) < String(b)))
	var out: Array[Dictionary] = []
	var next := 0
	for kind: StringName in kinds:
		for n in int(pack.enemies[kind]):
			if next >= cells.size():
				return out
			_occupied[cells[next]] = true
			out.append({"kind": kind, "cell": cells[next]})
			next += 1
	return out


## The story prop's cell (StoryBook): a reachable, empty floor cell in a visible combat room other than
## the start, picked by its own hash so _rng (and so every existing floor) is untouched. Open cells
## (floor all round) first, so it never hides in a wall nook.
func _place_story() -> void:
	var blocked := {}
	for p in _plan.props:
		if FloorPlan.SOLID_PROPS.has(p.kind):
			blocked[p.cell] = true
	var reach := FloorPlan._reachable(_plan.layout(), _plan.start_cell, blocked)
	var start_room := _plan.room_at(_plan.start_cell)
	var taken := {_plan.start_cell: true, _plan.stairs_cell: true, _plan.terminal_cell: true, _plan.guild_cell: true}
	if not _plan.boss.is_empty():
		taken[_plan.boss.cell] = true
	var open: Array[Vector2i] = []
	var any: Array[Vector2i] = []
	for i in _plan.rooms.size():
		var room: Dictionary = _plan.rooms[i]
		if room.role != "combat" or room.get("hidden", false) or i == start_room:
			continue
		var rect: Rect2i = room.rect
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				var c := Vector2i(x, y)
				if _cell_at(c) != FLOOR or not reach.has(c) or _occupied.has(c) or taken.has(c) or _plan.room_at(c) != i:
					continue
				any.append(c)
				if _open_neighbours(c, true) == 8:
					open.append(c)
	var pool := open if not open.is_empty() else any
	if pool.is_empty():
		return
	var pick := absi(hash("story:%s:%d:%d" % [biome.id, _plan.floor_seed, _plan.depth])) % pool.size()
	_plan.story_cell = pool[pick]


# --- Quest steps (docs/QUEST_PLAN.md) ---

## A quest `use` step with `lock` (QuestLog): the vault's doorways become locked doors ('%' cells, like a
## cracked wall: walls until opened, passable for reachability), the room is sealed in the fog, and any pack
## inside leaves (nobody fights through a locked door). Runs after _populate and touches no _rng.
func _lock_quest_vault() -> void:
	var id := ""
	for st: Variant in quest_steps:
		if st is Dictionary and str(st.get("kind", "")) == "use" and bool(st.get("lock", false)):
			id = str(st.id)
	if id == "":
		return
	for i in _plan.rooms.size():
		var room: Dictionary = _plan.rooms[i]
		if room.role != "vault":
			continue
		var rect: Rect2i = room.rect
		var runs: Array[Array] = []
		if room.get("hidden", false):
			for k in range(_plan.secrets.size() - 1, -1, -1):
				var run: Array = _plan.secrets[k]
				if _touches(rect, run):
					runs.append(run)
					_plan.secrets.remove_at(k)
		else:
			runs = _openings(rect)
		if runs.is_empty() or runs.size() > 3:
			return
		for run: Array in runs:
			if run.size() > DOOR_MAX_WIDTH + 2:
				return
		var approach := NO_CELL
		for run: Array in runs:
			for c: Vector2i in run:
				_set_cell(c, SECRET)
		# After every cell is locked: a neighbour can be part of the door itself.
		for run: Array in runs:
			for c: Vector2i in run:
				for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var n: Vector2i = c + d
					if approach == NO_CELL and not rect.has_point(n) and _cell_at(n) == FLOOR:
						approach = n
		room.hidden = true
		for k in range(_plan.packs.size() - 1, -1, -1):
			if int(_plan.packs[k].room) == i:
				_plan.packs.remove_at(k)
		_plan.locks.append({"id": id, "room": i, "runs": runs, "approach": approach})
		_plan.quest_cells[id] = approach
		return


func _touches(rect: Rect2i, run: Array) -> bool:
	for c: Vector2i in run:
		if rect.grow(1).has_point(c) and not rect.has_point(c):
			return true
	return false


## Where every quest step's object goes (FloorPlan.quest_cells), by hash: `at` picks the room (QuestLog),
## and a read step moves the story prop there. Talk steps use the npc; a locked vault is placed already.
func _place_quest() -> void:
	if quest_steps.is_empty():
		return
	var blocked := {}
	for p in _plan.props:
		if FloorPlan.SOLID_PROPS.has(p.kind):
			blocked[p.cell] = true
	var lay := _plan.layout()
	var reach := FloorPlan._reachable(lay, _plan.start_cell, blocked)
	var taken := {_plan.start_cell: true, _plan.stairs_cell: true, _plan.terminal_cell: true, _plan.guild_cell: true,
		_plan.npc_cell: true}
	if not _plan.boss.is_empty():
		taken[_plan.boss.cell] = true
	for c: Vector2i in _plan.quest_cells.values():
		taken[c] = true
	var used_rooms := {}
	var story_moved := false
	for st: Variant in quest_steps:
		if not (st is Dictionary):
			continue
		var id := str(st.get("id", ""))
		var kind := str(st.get("kind", ""))
		if id == "" or _plan.quest_cells.has(id):
			continue
		if kind == "talk":
			if _plan.npc_cell != NO_CELL:
				_plan.quest_cells[id] = _plan.npc_cell
			continue
		if kind == "read" and str(st.get("at", "")) == "":
			_plan.quest_cells[id] = _plan.story_cell
			continue
		if kind == "read":
			taken.erase(_plan.story_cell)
		var at := str(st.get("at", "combat"))
		if at == "vault" and not _has_role("vault"):
			# No vault on this floor: it goes beside what it waits on (a read step next to its lock).
			var reqs: Array = st.get("requires", [])
			at = "near:%s" % reqs[0] if not reqs.is_empty() else "combat"
		var cell := _quest_cell(id, at, reach, taken, used_rooms)
		if cell == NO_CELL:
			_plan.quest_missing.append(id)
			continue
		_plan.quest_cells[id] = cell
		taken[cell] = true
		used_rooms[_plan.room_at(cell)] = true
		if kind == "read":
			_plan.story_cell = cell
			story_moved = true
		match kind:
			"sequence", "timed":
				_place_puzzle(st, cell, reach, taken)
			"push", "beam":
				taken.erase(cell)
				var room := _place_board(st, cell, reach, taken)
				used_rooms[room] = true
				if room < 0:
					continue
				cell = _plan.quest_cells[id]
		if bool(st.get("trail", false)):
			_plan.quest_trails[id] = _trail(lay, blocked, _plan.start_cell, cell)
	if not story_moved and _plan.story_cell != NO_CELL:
		taken[_plan.story_cell] = true


## Push and beam puzzles need more than free cells: crates want space round them, light wants straight lines.
## Tries the room `first` is in, then the floor's other combat rooms, and uses the first that holds the whole
## board. Returns that room, or -1 (FloorPlan.quest_missing: the floor is dealt again).
func _place_board(st: Dictionary, first: Vector2i, reach: Dictionary, taken: Dictionary) -> int:
	var id := str(st.id)
	var home := _plan.room_at(first)
	var rooms: Array[int] = []
	for i in _plan.rooms.size():
		var room: Dictionary = _plan.rooms[i]
		if i != home and room.role == "combat" and not room.get("hidden", false) and i != _plan.room_at(_plan.start_cell):
			rooms.append(i)
	rooms.sort_custom(func(a: int, b: int) -> bool:
		return hash("board:%s:%d:%d" % [id, _plan.floor_seed, a]) < hash("board:%s:%d:%d" % [id, _plan.floor_seed, b]))
	rooms.push_front(home)
	var solid := {}
	for p in _plan.props:
		if FloorPlan.SOLID_PROPS.has(p.kind):
			solid[p.cell] = true
	for i in rooms:
		if i < 0:
			continue
		var is_open := func(c: Vector2i) -> bool:
			return _cell_at(c) == FLOOR and reach.has(c) and not solid.has(c) and not taken.has(c) and _plan.room_at(c) == i
		var cells := _push_cells(st, _plan.rooms[i].rect, is_open) if str(st.kind) == "push" else _beam_cells(st, _plan.rooms[i].rect, is_open)
		if cells.is_empty():
			continue
		if str(st.kind) == "push":
			# Before the cells below count as taken, or there would be no ground left.
			var used: Array[Vector2i] = []
			used.assign(cells.values())
			_plan.quest_areas[id] = CratePuzzle.area_in(CratePuzzle.rect_round(used, 1), is_open)
		elif cells.has("%s@blocker" % id):
			_plan.quest_areas[id] = CratePuzzle.blocker_area(cells["%s@blocker" % id], cells.values(), is_open)
		for key: String in cells:
			_plan.quest_cells[key] = cells[key]
			taken[cells[key]] = true
		if str(st.kind) == "push":
			_puzzle_hazards(st, [cells[id], cells["%s@0" % id]] as Array[Vector2i])
		else:
			_puzzle_hazards(st, QuestLog.part_cells(st, _plan.quest_cells))
		return i
	_plan.quest_cells.erase(id)
	_plan.quest_missing.append(id)
	return -1


## Crates and plates for a push puzzle in one room: {quest_cells key: cell}, {} if they don't fit. Each crate
## is PUSH_MIN-PUSH_MAX pushes from its plate, with at least one corner on the way.
const PUSH_MIN := 3
const PUSH_MAX := 8
const PUSH_BEST := 6
const PUSH_TRIES := 5

func _push_cells(st: Dictionary, rect: Rect2i, is_open: Callable) -> Dictionary:
	for attempt in PUSH_TRIES:
		var out := _push_try(st, rect, is_open, attempt)
		if not out.is_empty():
			return out
	return {}


func _push_try(st: Dictionary, rect: Rect2i, is_open: Callable, attempt: int) -> Dictionary:
	var id := str(st.id)
	var area := CratePuzzle.area_in(rect, is_open)
	var by_hash: Array = area.keys()
	var salt := "push:%s:%d:%d:%d" % [id, _plan.floor_seed, _plan.depth, attempt]
	by_hash.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return hash("%s:%s" % [salt, a]) < hash("%s:%s" % [salt, b]))
	var crates: Array[Vector2i] = []
	var pads: Array[Vector2i] = []
	for i in (st.get("parts", []) as Array).size():
		var found := false
		for c: Vector2i in by_hash:
			if _occupied.has(c) or _near_any(c, crates, 1) or _near_any(c, pads, 0):
				continue
			var best := NO_CELL
			var best_score := INF
			for p: Vector2i in by_hash:
				var way := absi(p.x - c.x) + absi(p.y - c.y)
				if way < PUSH_MIN or way > PUSH_MAX or p.x == c.x or p.y == c.y or _near_any(p, crates, 1) or _near_any(p, pads, 1):
					continue
				if absi(way - PUSH_BEST) < best_score:
					best_score = absi(way - PUSH_BEST)
					best = p
			if best == NO_CELL:
				continue
			crates.append(c)
			pads.append(best)
			found = true
			break
		if not found:
			return {}
	# The crates only get the ground round the board: it has to be enough.
	var used := crates + pads
	var small := CratePuzzle.area_in(CratePuzzle.rect_round(used, 1), is_open)
	if not CratePuzzle.create(crates, pads, small).solvable():
		return {}
	var out := {}
	for i in crates.size():
		out[id if i == 0 else "%s#%d" % [id, i]] = crates[i]
		out["%s@%d" % [id, i]] = pads[i]
	return out


static func _near_any(c: Vector2i, cells: Array[Vector2i], r: int) -> bool:
	for o in cells:
		if maxi(absi(o.x - c.x), absi(o.y - c.y)) <= r:
			return true
	return false


## A lamp, mirrors and a target for a beam puzzle in one room: {quest_cells key: cell}, {} if they don't fit.
## Built leg by leg along rows and columns from hash-picked lamp spots; the light never crosses itself.
const BEAM_LEG_MIN := 3
const BEAM_LEG_MAX := 7

func _beam_cells(st: Dictionary, rect: Rect2i, is_open: Callable) -> Dictionary:
	var id := str(st.id)
	var salt := "beam:%s:%d:%d" % [id, _plan.floor_seed, _plan.depth]
	var spots: Array[Vector2i] = []
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if is_open.call(Vector2i(x, y)):
				spots.append(Vector2i(x, y))
	spots.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return hash("%s:%s" % [salt, a]) < hash("%s:%s" % [salt, b]))
	var legs := (st.get("parts", []) as Array).size() + 1
	# Short legs only where long ones don't fit.
	for shortest in [BEAM_LEG_MIN, 2]:
		for lamp in spots:
			for k in 4:
				var going := BeamPuzzle.DIRS[(k + absi(hash("%s:%s:way" % [salt, lamp]))) % 4]
				var stops: Array[Vector2i] = [lamp]
				if _beam_leg(stops, {lamp: true}, going, legs, shortest, is_open, salt):
					var out := {"%s@lamp" % id: stops[0], "%s@eye" % id: stops[-1]}
					for i in range(1, stops.size() - 1):
						out[id if i == 1 else "%s#%d" % [id, i - 1]] = stops[i]
					if st.get("blocker", null) is Dictionary:
						var spot := _blocker_spot(stops, is_open, salt)
						if spot == NO_CELL:
							continue
						out["%s@blocker" % id] = spot
					return out
	return {}


## A cell the light crosses, well clear of the lamp, mirrors and target, that a crate there can be shoved out of.
func _blocker_spot(stops: Array[Vector2i], is_open: Callable, salt: String) -> Vector2i:
	var path := BeamPuzzle.path_cells(stops[0], stops.slice(1, -1), stops[-1])
	var spots := path.filter(func(c: Vector2i) -> bool: return not _near_any(c, stops, 1))
	spots.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return hash("%s:block:%s" % [salt, a]) < hash("%s:block:%s" % [salt, b]))
	for c: Vector2i in spots:
		var area := CratePuzzle.blocker_area(c, stops, is_open)
		if area.has(c) and CratePuzzle.create_blocker(c, area, path).solvable():
			return c
	return NO_CELL


## Extends the light by one leg and then the rest (depth first); true when all of them fit.
func _beam_leg(stops: Array[Vector2i], used: Dictionary, going: Vector2i, legs: int, shortest: int, is_open: Callable, salt: String) -> bool:
	if legs == 0:
		return true
	var at := stops[-1]
	var run: Array[Vector2i] = []
	for i in range(1, BEAM_LEG_MAX + 1):
		var c := at + going * i
		if not is_open.call(c) or used.has(c):
			break
		run.append(c)
	var lengths: Array = range(shortest, run.size() + 1)
	lengths.sort_custom(func(a: int, b: int) -> bool: return hash("%s:%s:%d" % [salt, at, a]) < hash("%s:%s:%d" % [salt, at, b]))
	for n: int in lengths:
		var crossed := used.duplicate()
		for i in n:
			crossed[run[i]] = true
		stops.append(run[n - 1])
		var turn := 1 if hash("%s:%s:turn" % [salt, run[n - 1]]) % 2 == 0 else -1
		for side: int in [turn, -turn]:
			if _beam_leg(stops, crossed, Vector2i(-going.y, going.x) * side, legs - 1, shortest, is_open, salt):
				return true
		stops.pop_back()
	return false


## A puzzle's other parts, spread out in the first part's room (each as far from the others as the room
## allows), then its moving hazards: each sweeps the room's full width (or depth) through the middle of
## two parts, so the walk between them crosses its path. Hash-picked, so `_rng` isn't shifted.
func _place_puzzle(st: Dictionary, first: Vector2i, reach: Dictionary, taken: Dictionary) -> void:
	var id := str(st.id)
	var parts: Array[Vector2i] = [first]
	var count := (st.get("parts", []) as Array).size()
	for i in range(1, count):
		var pool := _free_cells_around(first, 2, 7, reach, taken)
		var best := NO_CELL
		var best_score := -1.0
		for c in pool:
			var score := 1000.0
			for other in parts:
				score = minf(score, _cell_distance(c, other))
			if _open_neighbours(c, true) == 8:
				score += 0.5
			score += float(absi(hash("puzzle:%s:%d:%d:%d" % [id, i, c.x, c.y])) % 100) * 0.001
			if score > best_score:
				best_score = score
				best = c
		if best == NO_CELL:
			break
		parts.append(best)
		taken[best] = true
		_plan.quest_cells["%s#%d" % [id, i]] = best
	_puzzle_hazards(st, parts)


## A puzzle's moving hazards, sweeping across the way between its parts.
func _puzzle_hazards(st: Dictionary, parts: Array[Vector2i]) -> void:
	if parts.size() < 2:
		return
	var id := str(st.id)
	var room := _plan.room_at(parts[0])
	for k in mini(int(st.get("hazards", 0)), parts.size() - 1 if parts.size() > 2 else 1):
		var a := parts[k % parts.size()]
		var b := parts[(k + 1) % parts.size()]
		var mid := Vector2i(roundi((a.x + b.x) * 0.5), roundi((a.y + b.y) * 0.5))
		# Sweep across the line between the two parts: along x when they're apart in y, else along y.
		var along := Vector2i(1, 0) if absi(a.y - b.y) >= absi(a.x - b.x) else Vector2i(0, 1)
		# Between the parts may be a wall or furniture: take the nearest free floor to sweep from.
		for d in [1, -1, 2, -2, 3, -3]:
			if _cell_at(mid) == FLOOR and not _solid_at(mid):
				break
			mid = Vector2i(roundi((a.x + b.x) * 0.5), roundi((a.y + b.y) * 0.5)) + Vector2i(along.y, along.x) * d
		if _cell_at(mid) != FLOOR or _solid_at(mid):
			continue
		var lo := mid
		var hi := mid
		while _cell_at(lo - along) == FLOOR and not _solid_at(lo - along) and _plan.room_at(lo - along) == room and (hi - lo).length() < 12:
			lo -= along
		while _cell_at(hi + along) == FLOOR and not _solid_at(hi + along) and _plan.room_at(hi + along) == room and (hi - lo).length() < 12:
			hi += along
		if (hi - lo).length() < 3.0:
			continue
		_plan.hazards.append({"id": id, "a": lo, "b": hi, "look": str(st.get("hazard_look", "blade")),
			"phase": float(absi(hash("hazard:%s:%d" % [id, k])) % 100) / 100.0})


## The set's moving hazards (BiomeDefinition.hazard_look): from floor 2, sweeping across the middle of
## combat rooms (never the start room, a hidden room, the boss's or a puzzle's), along the room's longer
## open run. Hash-picked after everything else, so the rest of the floor is unchanged.
func _place_hazards(depth: int) -> void:
	if biome.hazards_per_floor <= 0 or biome.hazard_look == "" or depth < 2:
		return
	var want := biome.hazards_per_floor + (1 if depth >= 4 else 0)
	var start_room := _plan.room_at(_plan.start_cell)
	var skip := {start_room: true, _plan.room_at(_plan.stairs_cell): true}
	for h: Dictionary in _plan.hazards:
		skip[_plan.room_at(h.a)] = true
	var rooms: Array[int] = []
	for i in _plan.rooms.size():
		var room: Dictionary = _plan.rooms[i]
		if room.role == "combat" and not room.get("hidden", false) and not skip.has(i):
			rooms.append(i)
	rooms.sort_custom(func(x: int, y: int) -> bool:
		return hash("hazard_room:%d:%d:%d" % [_plan.floor_seed, depth, x]) < hash("hazard_room:%d:%d:%d" % [_plan.floor_seed, depth, y]))
	for i in rooms:
		if want <= 0:
			break
		var run := _room_sweep(i)
		if run.is_empty():
			continue
		_plan.hazards.append({"id": "", "a": run[0], "b": run[1], "look": biome.hazard_look,
			"phase": float(absi(hash("hazard_phase:%d:%d" % [_plan.floor_seed, i])) % 100) / 100.0})
		want -= 1


## The longest straight floor run (5-12 cells) through a room's centre, along x or y: [a, b], or [].
func _room_sweep(i: int) -> Array[Vector2i]:
	var center: Vector2i = _plan.rooms[i].center
	var best: Array[Vector2i] = []
	if not _clear_for_sweep(center):
		return best
	for along: Vector2i in [Vector2i(1, 0), Vector2i(0, 1)]:
		var lo := center
		var hi := center
		while _clear_for_sweep(lo - along) and _plan.room_at(lo - along) == i and (hi - lo).length() < 12:
			lo -= along
		while _clear_for_sweep(hi + along) and _plan.room_at(hi + along) == i and (hi - lo).length() < 12:
			hi += along
		if (hi - lo).length() >= 5.0 and (best.is_empty() or (hi - lo).length() > (best[1] - best[0]).length()):
			best = [lo, hi]
	return best


## Open floor a hazard's track can be laid on: nothing solid, not a bridge, and rails don't cross a floor trap.
func _clear_for_sweep(cell: Vector2i) -> bool:
	if _cell_at(cell) != FLOOR or _solid_at(cell):
		return false
	if not HazardTrack.RAILS.has(biome.hazard_look):
		return true
	for b: Dictionary in _plan.bridges:
		if (b.cells as Array).has(cell):
			return false
	return not _plan.props.any(func(p: Dictionary) -> bool: return p.cell == cell)


func _has_role(role: String) -> bool:
	for room in _plan.rooms:
		if room.role == role:
			return true
	return false


func _quest_cell(id: String, at: String, reach: Dictionary, taken: Dictionary, used_rooms: Dictionary) -> Vector2i:
	var pool_rooms: Array[int] = []
	var start_room := _plan.room_at(_plan.start_cell)
	if at.begins_with("near:"):
		var anchor: Vector2i = _plan.quest_cells.get(at.substr(5), NO_CELL)
		if anchor != NO_CELL:
			var near := _free_cells_around(anchor, 1, 3, reach, taken)
			if not near.is_empty():
				return near[absi(hash("quest:%s:%d:%d" % [id, _plan.floor_seed, _plan.depth])) % near.size()]
		at = "combat"
	if at == "start":
		var near := _free_cells_around(_plan.start_cell, 3, 6, reach, taken)
		if not near.is_empty():
			return near[absi(hash("quest:%s:%d:%d" % [id, _plan.floor_seed, _plan.depth])) % near.size()]
		at = "combat"
	for i in _plan.rooms.size():
		var room: Dictionary = _plan.rooms[i]
		match at:
			"vault":
				if room.role == "vault":
					pool_rooms.append(i)
			_:
				if room.role != "combat" or room.get("hidden", false) or i == start_room:
					continue
				if at.begins_with("prefab:") and String(room.prefab) != at.substr(7):
					continue
				pool_rooms.append(i)
	if at.begins_with("prefab:") and pool_rooms.is_empty():
		return _quest_cell(id, "combat", reach, taken, used_rooms)
	if at == "far":
		var best := -1
		var best_d := -1.0
		for i in pool_rooms:
			var d := _cell_distance(_plan.rooms[i].center, _plan.start_cell)
			if d > best_d and not used_rooms.has(i):
				best_d = d
				best = i
		if best >= 0:
			pool_rooms.assign([best])
	var fresh: Array[int] = []
	for i in pool_rooms:
		if not used_rooms.has(i):
			fresh.append(i)
	if not fresh.is_empty():
		pool_rooms = fresh
	var open: Array[Vector2i] = []
	var any: Array[Vector2i] = []
	for i in pool_rooms:
		var rect: Rect2i = _plan.rooms[i].rect
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				var c := Vector2i(x, y)
				if _cell_at(c) != FLOOR or not reach.has(c) or _occupied.has(c) or taken.has(c) or _plan.room_at(c) != i:
					continue
				any.append(c)
				if _open_neighbours(c, true) == 8:
					open.append(c)
	var pool := open if not open.is_empty() else any
	if pool.is_empty():
		return NO_CELL if at == "combat" else _quest_cell(id, "combat", reach, taken, used_rooms)
	return pool[absi(hash("quest:%s:%d:%d" % [id, _plan.floor_seed, _plan.depth])) % pool.size()]


func _free_cells_around(center: Vector2i, min_r: int, max_r: int, reach: Dictionary, taken: Dictionary) -> Array[Vector2i]:
	var open: Array[Vector2i] = []
	var any: Array[Vector2i] = []
	var room := _plan.room_at(center)
	for y in range(center.y - max_r, center.y + max_r + 1):
		for x in range(center.x - max_r, center.x + max_r + 1):
			var c := Vector2i(x, y)
			if maxi(absi(x - center.x), absi(y - center.y)) < min_r:
				continue
			if _cell_at(c) != FLOOR or not reach.has(c) or _occupied.has(c) or taken.has(c):
				continue
			if room >= 0 and _plan.room_at(c) != room:
				continue
			any.append(c)
			if _open_neighbours(c, true) == 8:
				open.append(c)
	return open if not open.is_empty() else any


## Footprints from the start to a step: the cells of a shortest walk (4-way BFS), start excluded.
func _trail(lay: ArenaLayout, blocked: Dictionary, from: Vector2i, to: Vector2i) -> Array[Vector2i]:
	var came := {from: from}
	var frontier: Array[Vector2i] = [from]
	var head := 0
	while head < frontier.size():
		var c: Vector2i = frontier[head]
		head += 1
		if c == to:
			break
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var n := c + d
			if lay.is_walkable(n) and not blocked.has(n) and not came.has(n):
				came[n] = c
				frontier.append(n)
	var out: Array[Vector2i] = []
	if not came.has(to):
		return out
	var c := to
	while c != from:
		out.push_front(c)
		c = came[c]
	return out


## Where a story character waits to be talked to (a chapter's `npc`, StoryNpc): an open floor cell a few
## steps from the start, in the start room when it has one, picked by its own hash like the story prop.
func _place_npc() -> void:
	var blocked := {}
	for p in _plan.props:
		if FloorPlan.SOLID_PROPS.has(p.kind):
			blocked[p.cell] = true
	var reach := FloorPlan._reachable(_plan.layout(), _plan.start_cell, blocked)
	var start_room := _plan.room_at(_plan.start_cell)
	var taken := {_plan.start_cell: true, _plan.stairs_cell: true, _plan.terminal_cell: true, _plan.guild_cell: true,
		_plan.story_cell: true}
	var open: Array[Vector2i] = []
	var any: Array[Vector2i] = []
	for y in range(_plan.start_cell.y - 4, _plan.start_cell.y + 5):
		for x in range(_plan.start_cell.x - 4, _plan.start_cell.x + 5):
			var c := Vector2i(x, y)
			if maxi(absi(x - _plan.start_cell.x), absi(y - _plan.start_cell.y)) < 2:
				continue
			if _cell_at(c) != FLOOR or not reach.has(c) or _occupied.has(c) or taken.has(c):
				continue
			if start_room >= 0 and _plan.room_at(c) != start_room:
				continue
			any.append(c)
			if _open_neighbours(c, true) == 8:
				open.append(c)
	var pool := open if not open.is_empty() else any
	if pool.is_empty():
		return
	_plan.npc_cell = pool[absi(hash("npc:%s:%d:%d" % [biome.id, _plan.floor_seed, _plan.depth])) % pool.size()]


func _random_room_cell(room: int, interior_only: bool) -> Vector2i:
	var rect: Rect2i = _plan.rooms[room].rect
	var inset := 1 if interior_only else 0
	if rect.size.x <= inset * 2 or rect.size.y <= inset * 2:
		return NO_CELL
	for attempt in 40:
		var c := rect.position + Vector2i(_rng.randi_range(inset, rect.size.x - 1 - inset), _rng.randi_range(inset, rect.size.y - 1 - inset))
		if _cell_at(c) == FLOOR and not _occupied.has(c) and c != _plan.start_cell and c != _plan.stairs_cell:
			return c
	return NO_CELL


# --- Grid helpers ---

func _cell_at(cell: Vector2i) -> int:
	if cell.x < 0 or cell.y < 0 or cell.x >= _w or cell.y >= _h:
		return VOID
	return _cells[cell.y * _w + cell.x]


func _set_cell(cell: Vector2i, value: int) -> void:
	_cells[cell.y * _w + cell.x] = value


func _cell_distance(a: Vector2i, b: Vector2i) -> float:
	return Vector2(a).distance_to(Vector2(b))


func _to_rows() -> PackedStringArray:
	var rows := PackedStringArray()
	for y in _h:
		var line := _cells.slice(y * _w, (y + 1) * _w)
		if y == _plan.start_cell.y:
			line[_plan.start_cell.x] = "P".unicode_at(0)
		rows.append(line.get_string_from_ascii())
	return rows


## Dresses the Green Room and Guild Hall (SAFE_ROOM_FURNITURE), picked by its own hash so _rng (and so
## every existing floor) is untouched. A piece goes on floor against a wall, two cells or more from the
## concierge / coach (the respawn spots), not next to a door or another piece, and only if the rest of
## the room's floor stays connected.
func _furnish_safe_rooms() -> void:
	for room: int in [_plan.green_room, _plan.guild_room]:
		if room < 0:
			continue
		var role: String = _plan.rooms[room].role
		var rect: Rect2i = _plan.rooms[room].rect
		var center := _plan.terminal_cell if role == "green_room" else _plan.guild_cell
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("furniture:%s:%d:%d:%s" % [biome.id, _plan.floor_seed, _plan.depth, role])
		var floor_cells: Array[Vector2i] = []
		var candidates: Array[Vector2i] = []
		for y in range(rect.position.y, rect.end.y):
			for x in range(rect.position.x, rect.end.x):
				var c := Vector2i(x, y)
				if _cell_at(c) != FLOOR:
					continue
				floor_cells.append(c)
				if _furniture_spot(c, rect, center):
					candidates.append(c)
		# Fisher-Yates with the room's own RNG.
		for i in range(candidates.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var t := candidates[i]
			candidates[i] = candidates[j]
			candidates[j] = t
		# Against the back walls (up / left: the camera sees the piece's front) before the front walls.
		var back: Array[Vector2i] = []
		var front: Array[Vector2i] = []
		for c in candidates:
			(back if _cell_at(c + Vector2i.UP) == WALL or _cell_at(c + Vector2i.LEFT) == WALL else front).append(c)
		candidates = back + front
		var kinds: Array = (SAFE_ROOM_FURNITURE[role] as Array).duplicate()
		for i in range(kinds.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var t: Variant = kinds[i]
			kinds[i] = kinds[j]
			kinds[j] = t
		var placed := {}
		var count := mini(clampi(floor_cells.size() / SAFE_ROOM_FURNITURE_CELLS, 3, SAFE_ROOM_FURNITURE_MAX), candidates.size() / 2)
		for c in candidates:
			if placed.size() >= count:
				break
			var crowded := false
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if placed.has(c + Vector2i(dx, dy)):
						crowded = true
			if crowded:
				continue
			placed[c] = true
			if not _room_connected(floor_cells, placed, center):
				placed.erase(c)
				continue
			_occupied[c] = true
			# Sprites face down-left; one with its back to a left-hand wall is mirrored to face down-right.
			var flip := _cell_at(c + Vector2i.LEFT) == WALL and _cell_at(c + Vector2i.UP) != WALL
			_plan.furniture.append({"kind": kinds[(placed.size() - 1) % kinds.size()], "cell": c, "flip": flip})


func _furniture_spot(c: Vector2i, rect: Rect2i, center: Vector2i) -> bool:
	if _occupied.has(c) or c == _plan.story_cell or c == _plan.npc_cell or maxi(absi(c.x - center.x), absi(c.y - center.y)) < 2:
		return false
	var against_wall := false
	for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
		if _cell_at(c + d) == WALL:
			against_wall = true
	if not against_wall:
		return false
	# Keep doorways and corridor mouths clear: no door, cracked wall or outside floor next to it.
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var n := c + Vector2i(dx, dy)
			var ch := _cell_at(n)
			if ch == DOOR or ch == SECRET or (ch == FLOOR and not rect.has_point(n)):
				return false
	return true


## Whether every floor cell of the room not under furniture is reachable from `start`.
func _room_connected(floor_cells: Array[Vector2i], blocked: Dictionary, start: Vector2i) -> bool:
	var open := {}
	for c in floor_cells:
		if not blocked.has(c):
			open[c] = true
	if not open.has(start):
		return false
	var seen := {start: true}
	var frontier: Array[Vector2i] = [start]
	while not frontier.is_empty():
		var c: Vector2i = frontier.pop_back()
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var n := c + d
			if open.has(n) and not seen.has(n):
				seen[n] = true
				frontier.append(n)
	return seen.size() == open.size()


# --- Set dressing ---

## Plain rooms get one of the set's themes (BiomeDefinition.themes): runs of the theme's wall pieces along
## the back walls (the ones the camera sees) and a group or two of its centre pieces. Manor rooms are
## bigger than the prefab inside them, so theirs get the wall pieces too. Runs after everything else with
## the rooms' own RNG, so packs, quests and hazards stand where they did, and keeps clear of them all.
func _dress_rooms() -> void:
	if biome.themes.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("dressing:%s:%d:%d" % [biome.id, _plan.floor_seed, _plan.depth])
	var turn := rng.randi_range(0, biome.themes.size() - 1)
	var keep := _dressing_keep_clear()
	for i in _plan.rooms.size():
		var room: Dictionary = _plan.rooms[i]
		var plain: bool = room.prefab == &"procedural"
		if room.role in ["green_room", "guild", "vault"] or room.get("hidden", false) or i == _plan.room_at(_plan.boss_arena.position) \
				or (not plain and biome.layout_style != "manor"):
			continue
		var theme: Dictionary = biome.themes[turn % biome.themes.size()]
		turn += 1
		if theme.has("groups"):
			_arrange_room(room, plain, theme, keep, rng)
			continue
		_dress_walls(room.rect, theme.wall, keep, rng)
		# The manor stamps a small room in the middle of a big one, which leaves the rest of it bare.
		if room.role == "combat" and (plain or (room.rect as Rect2i).get_area() >= BARE_ROOM_AREA):
			_dress_centre(room.rect, theme.centre, int(theme.run), keep, rng)
	_dress_arena(keep)
	_fill_bare_ground(keep, rng)
	_drop_lone_chairs()


## A quest or a doorway can keep a table out of a room: its chairs go too.
func _drop_lone_chairs() -> void:
	var skins := {}
	for p: Dictionary in _plan.props:
		skins[p.cell] = String(p.get("skin", ""))
	for i in range(_plan.props.size() - 1, -1, -1):
		var p: Dictionary = _plan.props[i]
		if String(p.get("skin", "")).trim_suffix("_back").ends_with("_chair") and not chair_faces_something(p, skins):
			_occupied.erase(p.cell)
			_plan.props.remove_at(i)


## Is there a table (or a piano) in front of this chair? `skins`: cell -> sprite of everything standing on the floor.
static func chair_faces_something(chair: Dictionary, skins: Dictionary) -> bool:
	var flip: bool = chair.get("flip", false)
	var looks := Vector2i.RIGHT if flip else Vector2i.DOWN
	if String(chair.skin).ends_with("_back"):
		looks = Vector2i.LEFT if flip else Vector2i.UP
	for k in range(1, CHAIR_SEES + 1):
		for side in range(-2, 3):
			if CHAIRS_FACE.has(StringName(skins.get(chair.cell + looks * k + Vector2i(looks.y, looks.x) * side, ""))):
				return true
	return false


## Cells dressing stays off: the way in and out, story and quest spots, footprints and hazard tracks.
func _dressing_keep_clear() -> Dictionary:
	var keep := {}
	var around := func(c: Vector2i, r: int) -> void:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				keep[c + Vector2i(dx, dy)] = true
	around.call(_plan.start_cell, 2)
	around.call(_plan.stairs_cell, 2)
	for c: Vector2i in [_plan.story_cell, _plan.npc_cell]:
		around.call(c, 1)
	for c: Vector2i in _plan.quest_cells.values():
		around.call(c, 1)
	for area: Dictionary in _plan.quest_areas.values():
		for c: Vector2i in area:
			around.call(c, 1)
	for st: Variant in quest_steps:
		if st is Dictionary and str(st.get("kind", "")) == "beam" and _plan.quest_cells.has("%s@eye" % st.id):
			for c in BeamPuzzle.path_cells(_plan.quest_cells["%s@lamp" % st.id], QuestLog.part_cells(st, _plan.quest_cells), _plan.quest_cells["%s@eye" % st.id]):
				keep[c] = true
	for trail: Array in _plan.quest_trails.values():
		for c: Vector2i in trail:
			keep[c] = true
	for gate: Array in _plan.boss_gates:
		for c: Vector2i in gate:
			around.call(c, 2)
	for l: Dictionary in _plan.locks:
		around.call(l.approach, 2)
	for b: Dictionary in _plan.bridges:
		for c: Vector2i in b.cells:
			around.call(c, 1)
	for c: Vector2i in _riverside:
		keep[c] = true
	for h: Dictionary in _plan.hazards:
		var along := ((h.b as Vector2i) - (h.a as Vector2i)).sign()
		var c: Vector2i = h.a
		while c != h.b + along:
			around.call(c, 1)
			c += along
	return keep


func _dress_walls(rect: Rect2i, kinds: Array, keep: Dictionary, rng: RandomNumberGenerator) -> void:
	var spots: Array[Vector2i] = []
	var walls := 0
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var c := Vector2i(x, y)
			if _cell_at(c) != FLOOR or (_cell_at(c + Vector2i.UP) != WALL and _cell_at(c + Vector2i.LEFT) != WALL):
				continue
			walls += 1
			if _furniture_spot(c, rect, rect.get_center()):
				spots.append(c)
	var left := clampi(walls * 2 / 5, 0, WALL_DRESSING_MAX)
	while left > 0 and not spots.is_empty():
		var from := spots[rng.randi_range(0, spots.size() - 1)]
		var along := Vector2i.RIGHT if _cell_at(from + Vector2i.UP) == WALL else Vector2i.DOWN
		var skin := StringName(kinds[rng.randi_range(0, kinds.size() - 1)])
		for k in rng.randi_range(1, 3):
			var c := from + along * k - along
			if left <= 0 or not spots.has(c) or not _dressing_fits(c, keep):
				break
			_add_dressing(skin, c)
			spots.erase(c)
			left -= 1
		# A gap before the next run, whatever happened to this one.
		for k in range(-1, 4):
			spots.erase(from + along * k)


# --- Arranged rooms (BiomeDefinition.themes with `groups`) ---

## Longest stretches of one back wall that get a pattern.
const ARRANGED_STRETCHES := 2
## Floor kept clear all round a group in the middle of a room: a wide mob's walk.
const GROUP_MARGIN := 2


## A room somebody furnished: a matching pattern centred on each back wall, and a group in the middle.
func _arrange_room(room: Dictionary, plain: bool, theme: Dictionary, keep: Dictionary, rng: RandomNumberGenerator) -> void:
	for wall: Vector2i in [Vector2i.UP, Vector2i.LEFT]:
		var stretches := _wall_stretches(room.rect, wall, keep)
		for k in mini(ARRANGED_STRETCHES, stretches.size()):
			_arrange_wall(stretches[k], theme, keep)
	if room.role != "combat":
		return
	if plain:
		_arrange_middle(room.rect, theme, keep, rng)
	elif (room.rect as Rect2i).get_area() >= BARE_ROOM_AREA:
		# The manor stamps a small room in a big one: furnish the biggest part that's left.
		_arrange_middle(_biggest_bare(room.rect), theme, keep, rng)


## Unbroken stretches of free cells along the walls on one side of a room, longest first.
func _wall_stretches(rect: Rect2i, wall: Vector2i, keep: Dictionary) -> Array[Array]:
	var out: Array[Array] = []
	var along := Vector2i(absi(wall.y), absi(wall.x))
	var across := Vector2i(absi(wall.x), absi(wall.y))
	var length := rect.size.x if along.x == 1 else rect.size.y
	var depth := rect.size.y if along.x == 1 else rect.size.x
	for d in depth:
		var run: Array[Vector2i] = []
		for i in length + 1:
			var c := rect.position + across * d + along * i
			if i < length and _cell_at(c) == FLOOR and _cell_at(c + wall) == WALL and _furniture_spot(c, rect, rect.get_center()) \
					and not keep.has(c):
				run.append(c)
				continue
			if not run.is_empty():
				out.append(run)
				run = []
	out.sort_custom(func(a: Array, b: Array) -> bool:
		return a.size() > b.size() or (a.size() == b.size() and (a[0].y < b[0].y or (a[0].y == b[0].y and a[0].x < b[0].x))))
	return out


## The longest of the theme's wall patterns that centres on the stretch exactly, or nearly if none does. A piece that
## would close something off takes its opposite number with it.
func _arrange_wall(cells: Array, theme: Dictionary, keep: Dictionary) -> void:
	var best := ""
	for pattern: String in theme.walls:
		if pattern.length() > cells.size():
			continue
		var centred := (cells.size() - pattern.length()) % 2 == 0
		var best_centred := best != "" and (cells.size() - best.length()) % 2 == 0
		if best == "" or (centred and not best_centred) or (centred == best_centred and pattern.length() > best.length()):
			best = pattern
	var from := (cells.size() - best.length()) / 2
	for i in (best.length() + 1) / 2:
		var j := best.length() - 1 - i
		if best[i] == "." or not _dressing_fits(cells[from + i], keep) or not _dressing_fits(cells[from + j], keep):
			continue
		_add_dressing(str(theme.dressing[best[i]]), cells[from + i])
		if i != j:
			_add_dressing(str(theme.dressing[best[j]]), cells[from + j])


## One of the theme's groups in the middle of `area`, or two of it, evenly spaced, down a long room. All of a group or
## none of it; mobs and traps already standing there move over.
func _arrange_middle(area: Rect2i, theme: Dictionary, keep: Dictionary, rng: RandomNumberGenerator) -> void:
	var fits: Array[Dictionary] = []
	for g: Array in theme.groups:
		for transpose: bool in [false, true]:
			var size := Vector2i(str(g[0]).length(), g.size())
			if transpose:
				size = Vector2i(size.y, size.x)
			if size.x + GROUP_MARGIN * 2 <= area.size.x and size.y + GROUP_MARGIN * 2 <= area.size.y:
				fits.append({"rows": g, "transpose": transpose, "size": size})
	# Any that fits, then the others: the first pick can be in the way of a quest.
	while not fits.is_empty():
		var pick: Dictionary = fits.pop_at(rng.randi_range(0, fits.size() - 1))
		var prefab := RoomPrefab.new()
		prefab.rows = PackedStringArray(pick.rows)
		var rows := prefab.transformed_rows(pick.transpose, false, false)
		var dressing := RoomPrefab.turned_dressing(theme.dressing, pick.transpose, false, false)
		var size: Vector2i = pick.size
		var along := Vector2i.RIGHT if area.size.x >= area.size.y else Vector2i.DOWN
		var length := area.size.x if along.x == 1 else area.size.y
		var own := size.x if along.x == 1 else size.y
		var middle := area.position + (area.size - size) / 2
		var placed := false
		if length >= own * 2 + GROUP_MARGIN * 3:
			var off := (own + maxi(GROUP_MARGIN, (length - own * 2) / 3) + 1) / 2
			var ends: Array[Vector2i] = [middle - along * off, middle + along * off]
			if ends.all(func(at: Vector2i) -> bool: return _group_fits(rows, at, keep)):
				for at in ends:
					_place_group(rows, dressing, at)
				placed = true
		if not placed and _group_fits(rows, middle, keep):
			_place_group(rows, dressing, middle)
			placed = true
		if placed:
			return


## Bare floor under a group and all round it (so it can't cut the room in two), nothing the player needs under it.
func _group_fits(rows: PackedStringArray, at: Vector2i, keep: Dictionary) -> bool:
	for y in range(-1, rows.size() + 1):
		for x in range(-1, rows[0].length() + 1):
			var c := at + Vector2i(x, y)
			if _cell_at(c) != FLOOR or _solid_at(c):
				return false
			var piece := y >= 0 and y < rows.size() and x >= 0 and x < rows[0].length() and rows[y][x] != "."
			if piece and keep.has(c):
				return false
	return true


func _place_group(rows: PackedStringArray, dressing: Dictionary, at: Vector2i) -> void:
	var rect := Rect2i(at, Vector2i(rows[0].length(), rows.size()))
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] == ".":
				continue
			var c := at + Vector2i(x, y)
			_move_over(c, rect)
			_add_dressing(str(dressing[rows[y][x]]), c)
	_plan.arrangements.append(rect)


## Whoever or whatever stands on `cell` (a mob, a trap) takes the nearest free floor outside `rect`.
func _move_over(cell: Vector2i, rect: Rect2i) -> void:
	if not _occupied.has(cell):
		return
	var to := NO_CELL
	for r in range(1, 8):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var c := cell + Vector2i(dx, dy)
				if maxi(absi(dx), absi(dy)) == r and _cell_at(c) == FLOOR and not _occupied.has(c) and not rect.has_point(c) \
						and c != _plan.stairs_cell and c != _plan.start_cell \
						and (to == NO_CELL or (c - cell).length_squared() < (to - cell).length_squared()):
					to = c
		if to != NO_CELL:
			break
	if to == NO_CELL:
		return
	_occupied.erase(cell)
	_occupied[to] = true
	for pack in _plan.packs:
		for e: Dictionary in pack.enemies:
			if e.cell == cell:
				e.cell = to
	for p in _plan.props:
		if p.cell == cell:
			p.cell = to


## The biggest rectangle of bare floor in a room.
func _biggest_bare(rect: Rect2i) -> Rect2i:
	var best := Rect2i()
	var heights := PackedInt32Array()
	heights.resize(rect.size.x)
	for y in rect.size.y:
		for x in rect.size.x:
			var c := rect.position + Vector2i(x, y)
			heights[x] = heights[x] + 1 if _cell_at(c) == FLOOR and not _solid_at(c) else 0
		for x in rect.size.x:
			var low := heights[x]
			for w in range(1, rect.size.x - x + 1):
				low = mini(low, heights[x + w - 1])
				if low == 0:
					break
				# Squarish beats long and thin: a group needs room both ways.
				if mini(w, low) * w * low > mini(best.size.x, best.size.y) * best.get_area():
					best = Rect2i(rect.position.x + x, rect.position.y + y - low + 1, w, low)
	return best


## Groups of centre pieces on open floor, off the room's middle (corridors cross there).
func _dress_centre(rect: Rect2i, kinds: Array, run: int, keep: Dictionary, rng: RandomNumberGenerator) -> void:
	var middle := rect.get_center()
	var spots: Array[Vector2i] = []
	for y in range(rect.position.y + 2, rect.end.y - 2):
		for x in range(rect.position.x + 2, rect.end.x - 2):
			var c := Vector2i(x, y)
			if maxi(absi(x - middle.x), absi(y - middle.y)) >= 2 and _open_neighbours(c, true) == 8:
				spots.append(c)
	for group in clampi(rect.get_area() / CENTRE_DRESSING_AREA, 1, 3):
		if spots.is_empty():
			return
		var from := spots[rng.randi_range(0, spots.size() - 1)]
		var along := Vector2i.RIGHT if rect.size.x >= rect.size.y else Vector2i.DOWN
		var skin := StringName(kinds[rng.randi_range(0, kinds.size() - 1)])
		for k in run:
			var c := from + along * k
			if not spots.has(c) or not _dressing_fits(c, keep):
				break
			_add_dressing(skin, c)
		for c: Vector2i in spots.duplicate():
			if maxi(absi(c.x - from.x), absi(c.y - from.y)) <= run + 2:
				spots.erase(c)


## The boss's room: the set's `arena` pieces in matching pairs along the two back walls, from the middle out. One cell
## deep, so the fight keeps its floor.
func _dress_arena(keep: Dictionary) -> void:
	var rect := _plan.boss_arena
	if rect.size == Vector2i.ZERO or biome.arena.is_empty():
		return
	var clear := keep.duplicate()
	if _plan.boss.has("cell"):
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				clear[(_plan.boss.cell as Vector2i) + Vector2i(dx, dy)] = true
	var pieces := 0
	for wall: Vector2i in [Vector2i.UP, Vector2i.LEFT, Vector2i.DOWN, Vector2i.RIGHT]:
		# The two back walls, where nothing hides behind the pieces. Open plans often have a gate there: then all four.
		if wall == Vector2i.DOWN and pieces >= ARENA_PIECES_MIN:
			return
		var along := Vector2i(absi(wall.y), absi(wall.x))
		var length := rect.size.x if along.x == 1 else rect.size.y
		var depth := rect.size.y if along.x == 1 else rect.size.x
		for i in range(1, length / 2, ARENA_GAP):
			var skin := biome.arena[(i / ARENA_GAP) % biome.arena.size()]
			for side: int in [-1, 1]:
				var c := rect.position + along * (length / 2 + side * i) + wall.maxi(0) * (depth - 1)
				# Rough outlines: the first floor cell in from the wall.
				for k in depth / 3:
					if _cell_at(c) == FLOOR:
						break
					c -= wall
				if _cell_at(c + wall) == WALL and _cell_distance(c, rect.get_center()) >= ARENA_CLEAR and _dressing_fits(c, clear):
					_add_dressing(skin, c)
					pieces += 1


## Open plans and outdoor sets leave wide bare ground between their rooms: the biggest empty squares each get one of the
## set's `scenes`, all of it or nothing.
func _fill_bare_ground(keep: Dictionary, rng: RandomNumberGenerator) -> void:
	if biome.scenes.is_empty():
		return
	# squares[c]: the side of the biggest empty square whose bottom right corner is c.
	var squares := PackedInt32Array()
	squares.resize(_w * _h)
	var found: Array[Vector3i] = []
	for y in range(1, _h):
		for x in range(1, _w):
			var c := Vector2i(x, y)
			if _cell_at(c) != FLOOR or _occupied.has(c) or _plan.boss_arena.has_point(c):
				continue
			var i := y * _w + x
			squares[i] = 1 + mini(squares[i - 1], mini(squares[i - _w], squares[i - _w - 1]))
			if squares[i] >= SCENE_SQUARE:
				found.append(Vector3i(x, y, squares[i]))
	found.sort_custom(func(a: Vector3i, b: Vector3i) -> bool:
		return a.z > b.z or (a.z == b.z and (a.y < b.y or (a.y == b.y and a.x < b.x))))
	var turn := rng.randi_range(0, biome.scenes.size() - 1)
	var used: Array[Rect2i] = []
	for f in found:
		if used.size() >= SCENES_PER_FLOOR:
			return
		var square := Rect2i(f.x - f.z + 1, f.y - f.z + 1, f.z, f.z)
		if used.any(func(r: Rect2i) -> bool: return r.intersects(square.grow(-1))):
			continue
		var at := _place_scene(biome.scenes[turn % biome.scenes.size()], square, keep, rng)
		if at.size != Vector2i.ZERO:
			used.append(at)
			_plan.arrangements.append(at)
			turn += 1


## Stands a scene in the middle of an empty square, turned any way round; returns the cells it takes (empty: no room).
func _place_scene(scene: Dictionary, square: Rect2i, keep: Dictionary, rng: RandomNumberGenerator) -> Rect2i:
	var room := RoomPrefab.new()
	room.rows = PackedStringArray(scene.rows)
	var transpose := rng.randi() % 2 == 0
	var flip_x := rng.randi() % 2 == 0
	var flip_y := rng.randi() % 2 == 0
	var rows := room.transformed_rows(transpose, flip_x, flip_y)
	var dressing := RoomPrefab.turned_dressing(scene.dressing, transpose, flip_x, flip_y)
	var rect := Rect2i(square.position, Vector2i(rows[0].length(), rows.size()))
	rect.position += (square.size - rect.size) / 2
	var pieces := {}
	for y in rows.size():
		for x in rows[y].length():
			if rows[y][x] != ".":
				var c := rect.position + Vector2i(x, y)
				if keep.has(c) or _occupied.has(c) or _cell_at(c) != FLOOR or _plan.room_at(c) in [_plan.green_room, _plan.guild_room] and _plan.room_at(c) >= 0:
					return Rect2i()
				pieces[c] = str(dressing[rows[y][x]])
	for c: Vector2i in pieces:
		if _dressing_fits(c, keep):
			_add_dressing(pieces[c], c)
	return rect


## Free floor off the keep-clear cells where a solid piece can't cut anything off: the open cells round it
## still join up without it.
func _dressing_fits(cell: Vector2i, keep: Dictionary) -> bool:
	if _occupied.has(cell) or keep.has(cell) or _cell_at(cell) != FLOOR:
		return false
	var ring: Array[Vector2i] = [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1),
		Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0)]
	var open: Array[bool] = []
	for d in ring:
		open.append(_cell_at(cell + d) in [FLOOR, DOOR] and not _solid_at(cell + d))
	# Walk the ring: each stretch of open cells that touches a side of the piece is one way past it.
	var stretches := 0
	for i in 8:
		if open[i] and not open[(i + 7) % 8]:
			var touches := false
			for k in 8:
				if not open[(i + k) % 8]:
					break
				touches = touches or (i + k) % 2 == 1
			stretches += 1 if touches else 0
	return stretches <= 1


func _solid_at(cell: Vector2i) -> bool:
	if not _occupied.has(cell):
		return false
	for p in _plan.props:
		if p.cell == cell:
			return FloorPlan.SOLID_PROPS.has(p.kind)
	return cell == _plan.terminal_cell or cell == _plan.guild_cell
