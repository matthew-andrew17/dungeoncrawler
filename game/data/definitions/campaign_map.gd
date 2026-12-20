class_name CampaignMap
extends Resource
## A hand-built campaign map (docs/CAMPAIGN.md "Large hand-built levels", step C3): ASCII rows in a text
## file, authored rather than generated, on one of the roguelike's sets (its tiles, palette, enemies and
## boss). `to_plan` turns it into a FloorPlan, so ArenaMap, FloorBuilder, fog, the minimap and pathing all
## work unchanged. Difficulty is set by zone: every pack rolls its level inside the map's band; nothing
## scales to you. Pure: no scene or autoload access.
##
## Legend (on top of ArenaLayout's '#' wall, 'O' pillar or lone tree, '~' pit or water, '.' floor,
## ' ' void, '+' door, '%' cracked wall):
##   S start                         X map exit (to next_map)   B the set's boss
##   G a gate (hub maps: each G, in reading order, leads to the map named in `gates`; a hub needs no X)
##   * Continuity Pod (checkpoint: Interact to save; you wake at the last one used)
##   " tall grass (soft cover)      c crate      C chest      t trap
##   ? story prop                   n the map's `npc` (a quest-giver)   $ a shop terminal (town vendor)
##   a pack enemy: a letter from PACK_LEGEND (g grunt, s spitter, v supervisor, h hr_rep); letters within
##   PACK_REACH cells of each other form one pack.

## Map letters -> the set's enemy kinds (BiomeDefinition.enemies keys).
const PACK_LEGEND := {"g": &"grunt", "s": &"spitter", "v": &"supervisor", "h": &"hr_rep"}
const PROP_LEGEND := {"c": &"crate", "C": &"chest", "t": &"trap"}
## Pack letters this close (Chebyshev) to each other are one pack.
const PACK_REACH := 2
## The map is cut into CHUNK x CHUNK areas; each with enough floor is a "room" (packs, the minimap and the
## generator debug view use rooms).
const CHUNK := 12
const CHUNK_MIN_FLOOR := 8
const PASS_THROUGH := "#O~. +%"
const MARKS := "SXB\"cCt?n*$G"

@export var id: StringName = &""
@export var display_name: String = ""
## The set it's built on (a BiomeDefinition id): tiles, palette, enemies and boss.
@export var biome: StringName = &""
## Text file of the rows (res://data/campaign/maps/<id>.txt), one row per line.
@export_file("*.txt") var rows_file: String = ""
## Depth the map plays at (loot, org ramp) and the zone's enemy level band.
@export var depth: int = 1
@export var level_min: int = 1
@export var level_max: int = 1
## The map its exit (X) leads to; empty = the end of the road for now (the exit just checkpoints).
@export var next_map: StringName = &""
## A hub (the Gatehouse Camp): the maps its gates lead to, one per 'G' in reading order. Each is locked
## until a cleared map opens it (`unlocks`); the first is open from the start (CampaignState.open_gates).
@export var gates: Array[StringName] = []
## Gate maps this one opens when its exit is reached (CampaignState.clear_map).
@export var unlocks: Array[StringName] = []
## The character standing at 'n': {label, outfit (StoryNpc.OUTFITS), giver (CampaignQuests giver id), lines}.
@export var npc: Dictionary = {}
## Played once, the first time a campaign arrives here (CampaignState.flags "seen:<id>"): dialogue lines
## [{speaker, text (<= 200 chars), look?}] that say where you are and why (playtest 2026-12-16: "why am I
## starting in the grounds? what's happening?").
@export var intro: Array = []


## The map's rows as authored (trailing spaces kept; blank trailing lines dropped).
func source_rows() -> PackedStringArray:
	var out := PackedStringArray()
	if rows_file == "" or not FileAccess.file_exists(rows_file):
		return out
	for line in FileAccess.get_file_as_string(rows_file).replace("\r", "").split("\n"):
		out.append(line)
	while not out.is_empty() and out[out.size() - 1].strip_edges() == "":
		out.remove_at(out.size() - 1)
	return out


## Builds the FloorPlan. `floor_seed` only feeds the plan's seed field (the map itself never changes).
## `spawn_at` (a Pod's cell) moves the start next to that Pod (CampaignState.pod_cell).
func to_plan(floor_seed: int = 0, spawn_at: Vector2i = Vector2i(-1, -1)) -> FloorPlan:
	var plan := FloorPlan.new()
	plan.biome_id = biome
	plan.depth = depth
	plan.floor_seed = floor_seed
	var src := source_rows()
	var width := 0
	for row in src:
		width = maxi(width, row.length())
	plan.width = width
	plan.height = src.size()
	var fighters := {}
	var src_has_exit := false
	for row in src:
		src_has_exit = src_has_exit or row.contains("X")
	var rows := PackedStringArray()
	for y in src.size():
		var row := src[y].rpad(width)
		var out := ""
		for x in width:
			var ch := row[x]
			var cell := Vector2i(x, y)
			match ch:
				"S":
					plan.start_cell = cell
					out += ArenaLayout.SPAWN
					continue
				"X":
					plan.stairs_cell = cell
				"B":
					plan.boss = {"kind": &"boss", "cell": cell, "finale": false}
				"\"":
					plan.cover.append(cell)
				"?":
					plan.story_cell = cell
				"n":
					plan.npc_cell = cell
				"*":
					plan.pods.append(cell)
				"G":
					# A hub's gates are its exits: the first stands in for the stairs (minimap, checks).
					if not src_has_exit:
						plan.stairs_cell = cell
						src_has_exit = true
				"$":
					plan.terminal_cell = cell
				_:
					if PROP_LEGEND.has(ch):
						plan.props.append({"kind": PROP_LEGEND[ch], "cell": cell})
					elif PACK_LEGEND.has(ch):
						fighters[cell] = PACK_LEGEND[ch]
					elif PASS_THROUGH.contains(ch):
						out += ch
						continue
					else:
						out += ArenaLayout.VOID
						continue
			out += ArenaLayout.FLOOR
		rows.append(out)
	plan.rows = rows
	if spawn_at.x >= 0:
		_move_start(plan, spawn_at)
	_chunk_rooms(plan)
	_group_packs(plan, fighters)
	return plan


## Problems with the authored map (empty = fine): its file, marks, band, and the plan's own validation.
func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if id == &"":
		errors.append("campaign map has no id")
	if biome == &"":
		errors.append("%s: no biome" % id)
	if level_min < 1 or level_max < level_min:
		errors.append("%s: bad level band %d-%d" % [id, level_min, level_max])
	var src := source_rows()
	if src.is_empty():
		errors.append("%s: no rows (%s)" % [id, rows_file])
		return errors
	var counts := {}
	for row in src:
		for ch in row:
			if not (PASS_THROUGH.contains(ch) or MARKS.contains(ch) or PACK_LEGEND.has(ch)):
				errors.append("%s: unknown map char '%s'" % [id, ch])
				return errors
			counts[ch] = int(counts.get(ch, 0)) + 1
	if int(counts.get("S", 0)) != 1:
		errors.append("%s: needs exactly one 'S' (has %d)" % [id, int(counts.get("S", 0))])
	var exits := int(counts.get("X", 0))
	if exits > 1 or (exits == 0 and gates.is_empty()):
		errors.append("%s: needs exactly one 'X' (has %d)" % [id, exits])
	if int(counts.get("G", 0)) != gates.size():
		errors.append("%s: %d gate marks 'G' for %d gates" % [id, int(counts.get("G", 0)), gates.size()])
	for mark: String in ["B", "?", "n"]:
		if int(counts.get(mark, 0)) > 1:
			errors.append("%s: at most one '%s'" % [id, mark])
	for line: Variant in intro:
		if not (line is Dictionary) or str(line.get("speaker", "")) == "" or str(line.get("text", "")) == "":
			errors.append("%s: an intro line needs a speaker and text" % id)
		elif str(line.text).length() > 200:
			errors.append("%s: intro line over 200 characters" % id)
	if not errors.is_empty():
		return errors
	for e in to_plan().validate():
		errors.append("%s: %s" % [id, e])
	return errors


## The hub's gate cells, in reading order (gate i leads to gates[i]).
func gate_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var src := source_rows()
	for y in src.size():
		for x in src[y].length():
			if src[y][x] == "G":
				out.append(Vector2i(x, y))
	return out


## Wakes the party beside a Pod instead of at S: the nearest free floor cell to it.
func _move_start(plan: FloorPlan, near: Vector2i) -> void:
	var lay := ArenaLayout.new(plan.rows)
	var taken := {}
	for p: Dictionary in plan.props:
		taken[p.cell] = true
	for c in plan.pods:
		taken[c] = true
	for r in 4:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var c := near + Vector2i(dx, dy)
				if maxi(absi(dx), absi(dy)) == r and lay.is_walkable(c) and not taken.has(c) and c != plan.stairs_cell:
					_set_char(plan, plan.start_cell, ArenaLayout.FLOOR)
					_set_char(plan, c, ArenaLayout.SPAWN)
					plan.start_cell = c
					return


static func _set_char(plan: FloorPlan, cell: Vector2i, ch: String) -> void:
	var row := plan.rows[cell.y]
	plan.rows[cell.y] = row.substr(0, cell.x) + ch + row.substr(cell.x + 1)


## One room per CHUNK x CHUNK area with enough floor; the start's and the exit's areas are tagged.
func _chunk_rooms(plan: FloorPlan) -> void:
	var lay := ArenaLayout.new(plan.rows)
	for cy in ceili(plan.height / float(CHUNK)):
		for cx in ceili(plan.width / float(CHUNK)):
			var rect := Rect2i(cx * CHUNK, cy * CHUNK, CHUNK, CHUNK).intersection(Rect2i(0, 0, plan.width, plan.height))
			var floor_cells: Array[Vector2i] = []
			for y in range(rect.position.y, rect.end.y):
				for x in range(rect.position.x, rect.end.x):
					if lay.is_walkable(Vector2i(x, y)):
						floor_cells.append(Vector2i(x, y))
			if floor_cells.size() < CHUNK_MIN_FLOOR:
				continue
			var mid := rect.get_center()
			var center := floor_cells[0]
			for c in floor_cells:
				if (c - mid).length_squared() < (center - mid).length_squared():
					center = c
			var role := "combat"
			if rect.has_point(plan.start_cell):
				role = "start"
			elif rect.has_point(plan.stairs_cell):
				role = "stairs"
			plan.rooms.append({"rect": rect, "role": role, "prefab": &"campaign", "center": center})
	var start := plan.room_at(plan.start_cell)
	var stairs := plan.room_at(plan.stairs_cell)
	if start >= 0 and stairs >= 0:
		plan.critical_path = PackedInt32Array([start, stairs])


## Letters close together become one pack; each pack's level rolls inside the zone band (hashed, fixed).
func _group_packs(plan: FloorPlan, fighters: Dictionary) -> void:
	var cells: Array = fighters.keys()
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	var taken := {}
	for first: Vector2i in cells:
		if taken.has(first):
			continue
		var members: Array = []
		var frontier: Array[Vector2i] = [first]
		taken[first] = true
		while not frontier.is_empty():
			var c: Vector2i = frontier.pop_front()
			members.append({"kind": fighters[c], "cell": c})
			for other: Vector2i in cells:
				if not taken.has(other) and maxi(absi(other.x - c.x), absi(other.y - c.y)) <= PACK_REACH:
					taken[other] = true
					frontier.append(other)
		var id_n := plan.packs.size()
		var band := level_max - level_min + 1
		var level := level_min + absi(hash("%s:%d" % [id, id_n])) % band
		plan.packs.append({"id": id_n, "room": plan.room_at(first), "anchor": first, "level": level, "enemies": members})
		plan.budget_spent += members.size()
	plan.budget = plan.budget_spent
