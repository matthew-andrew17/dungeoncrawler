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
##   @ a door to a side place (`sides`, in reading order): another small map that brings you back to this spot
##   G a gate (hub maps: each G, in reading order, leads to the map named in `gates`; a hub needs no X)
##   * Continuity Pod (hubs only: Interact to save; you wake at the last one used)
##   " tall grass (soft cover)      c crate      C chest      t trap
##   ? story prop                   n the map's `npc` (a quest-giver)   $ a shop terminal (town vendor)
##   f more people (`folk`, in reading order)   o the middle of a `landmark`'s 3x3 '#' footprint
##   ^ a tree from `trees`          & a tree from `orchard` (MapTrees: a slim solid trunk you can see past)
##   | the boss arena's gates (`arena`): shut until everything before the boss is done
##   A-Z not used above: set dressing, `dressing` says which piece each letter is
##   d desk   p plant   w water cooler   x copier (solid furniture, dressed by the set's `prop_skins`)
##   1-9 a recording (`recordings`, in order: Interact to play it)
##   < > the ends of a moving hazard's track: '>' right of its '<' on the row, or straight below it (`hazard_look`)
##   A-Z in `step_marks`: a quest step's thing (`steps`)
##   = a plank bridge over '~' (each patch of them is one bridge; needs `river_flow`)
##   a pack enemy: a letter from PACK_LEGEND (g grunt, s spitter, v supervisor, h hr_rep; the Sewers also
##   have r rat, b fatberg, u unblocker, Lowfield e reaper, k crow, the Grounds and Wychwood a: the odd one out, a
##   toad or a boar, z: a scarecrow or a shambler, or a gargoyle, z a golem); letters within PACK_REACH cells of each other form one pack.

## Map letters -> the set's enemy kinds (BiomeDefinition.enemies keys).
const PACK_LEGEND := {"g": &"grunt", "s": &"spitter", "v": &"supervisor", "h": &"hr_rep",
	"r": &"rat", "b": &"fatberg", "u": &"unblocker", "e": &"reaper", "k": &"crow"}
## Letters that mean different creatures on different sets: the first of these the set has.
const PACK_EITHER := {"a": [&"toad", &"boar", &"security", &"gargoyle"], "z": [&"scarecrow", &"shambler", &"golem"]}
const PROP_LEGEND := {"c": &"crate", "C": &"chest", "t": &"trap",
	"d": &"desk", "p": &"plant", "w": &"cooler", "x": &"copier"}
const RECORDING_MARKS := "123456789"
## Pack letters this close (Chebyshev) to each other are one pack.
const PACK_REACH := 2
## The map is cut into CHUNK x CHUNK areas; each with enough floor is a "room" (packs, the minimap and the
## generator debug view use rooms).
const CHUNK := 12
const CHUNK_MIN_FLOOR := 8
## Landmark.KINDS, kept here so this stays free of scene scripts.
const LANDMARKS: Array[StringName] = [&"windmill", &"clock_tower"]
## The trees MapTrees draws, in the order of its sheet (TREES in art/tree_art.py), and what GroundCover paints: letter
## in a ground file -> column of its sheet (KINDS in art/ground_art.py; the small letter's rows run along the map's x).
## p ploughed, c crops, k kale, s stubble, y yard, o cobbles, m meadow, l leaf litter, h loose straw, g moss, u mud, a ash,
## f flagstones, r red carpet.
const TREE_KINDS: Array[StringName] = [&"oak", &"oak_wide", &"oak_autumn", &"pine", &"pine_tall", &"dead", &"ash", &"ash_wide",
	&"apple", &"poplar", &"lime", &"yew", &"cypress", &"chimney", &"chimney_tall", &"dormer", &"roof_tank"]
const GROUND := {"p": 0, "P": 1, "c": 2, "C": 3, "k": 4, "K": 5, "s": 6, "S": 7, "y": 8, "o": 9, "m": 10, "l": 11,
	"h": 12, "g": 13, "u": 14, "a": 15, "f": 16, "r": 17}
## The columns of the gate sheet, in order (art/gate_art.py STYLES), and which one a set gets by default.
const GATE_STYLES: Array[StringName] = [&"estate", &"wood", &"deep_wood", &"hill", &"lab", &"farm", &"mill", &"drawer", &"sluice", &"road",
	&"city", &"quay", &"market", &"records", &"boards", &"icehouse"]
const SET_GATES := {&"grounds": &"estate", &"wychwood": &"wood", &"cubicle_farm": &"lab", &"lowfield": &"farm", &"sewers": &"sluice", &"ashgate": &"city"}
const PASS_THROUGH := "#O~. +%"
const MARKS := "SXB\"cCtdpwx?nfo*$G@<>=^&|" + RECORDING_MARKS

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
## What the hub's gate to this map looks like (GATE_STYLES, art/gate_art.py); empty = one that suits its set.
@export var gate_style: StringName = &""
## Gate maps this one opens when its exit is reached (CampaignState.clear_map).
@export var unlocks: Array[StringName] = []
## Side places off this level, one per '@' in reading order: small maps of their own, never in the way of the story.
## Each names this map in `side_of`, its exit comes back to the door it was entered by, and it may be left unfinished.
@export var sides: Array[StringName] = []
@export var side_of: StringName = &""
## Who lives here instead of the set's own (the map's pack letters' kinds -> EnemyDefinition ids): a level's own
## creatures on a set other levels use too. Kinds left out stay the set's.
@export var cast: Dictionary = {}
## The character standing at 'n': {label, outfit (StoryNpc.OUTFITS), giver (CampaignQuests giver id), lines}.
@export var npc: Dictionary = {}
## Everyone else who lives here, one per 'f' in reading order: {label, outfit or sprite, giver?, lines,
## needs? (a campaign flag, e.g. "cleared:floor_31": they only turn up once it's set)}.
@export var folk: Array[Dictionary] = []
## Roofed buildings (outdoor sets): the cells inside each one's ring of '#'. A gap in the ring is the door (the roof
## lifts for whoever walks in); no gap = a shut cottage, solid all through.
@export var huts: Array[Rect2i] = []
## Blocks of terraced houses (Terrace): rectangles of solid '#' that get painted fronts and a pitched roof.
@export var terraces: Array[Rect2i] = []
## A building too big for a prop at 'o' (Landmark.KINDS), e.g. the windmill.
@export var landmark: StringName = &""
## Who stands at 'B' instead of the set's own boss (an EnemyDefinition id).
@export var boss: StringName = &""
## How dark it is here, instead of the set's own light (BiomeDefinition.ambient_darkness); -1 = the set's.
@export_range(-1.0, 0.9) var darkness: float = -1.0
## Painted tiles instead of the set's own (a SpriteMeta.TILESETS sheet): Floor 31 is Lowfield's fields between the
## Dungeon's filing drawers.
@export var tile_art: StringName = &""
## Played once, the first time a campaign arrives here (CampaignState.flags "seen:<id>"): dialogue lines
## [{speaker, text (<= 200 chars), look?}] that say where you are and why (playtest 2026-12-16: "why am I
## starting in the grounds? what's happening?").
@export var intro: Array = []
## A hub's homecomings: gate map id -> dialogue lines, played once, the first time the party is back here after
## clearing that map (CampaignState.homecoming).
@export var outros: Dictionary = {}
## The pause menu's Journal (CampaignState.journal), in the System AI's words: where the story stands on
## reaching this map, and what replaces that once its exit has been taken (empty: `journal` stays).
@export_multiline var journal: String = ""
@export_multiline var journal_done: String = ""
## Recordings left lying about, one per digit on the map ('1' plays the first): {label, lines} with the
## same dialogue lines as `intro` (CampaignRecording). Optional listening; nothing waits on them.
@export var recordings: Array[Dictionary] = []
## Letters on the map that are set dressing: "T" -> a SpriteMeta.PROPS sprite (art/dressing_art.py).
@export var dressing: Dictionary = {}
## The map's quest (QuestLog steps, the same dictionaries a show's chapters use; docs/QUEST_PLAN.md "Campaign
## maps"): the exit, and a boss's gates, wait for the main ones. `at` isn't used: `step_marks` says where they are.
@export var steps: Array = []
## Capital letters on the map -> what of a step stands there (QuestLog.cell_keys): "P" -> "sluice" (the step's
## thing, or a puzzle's first part), "Q" -> "sluice#1" (its second), "R" -> "crates@0" (a push puzzle's first plate),
## "L" -> "light@lamp", "light@eye" and "light@blocker" (a beam puzzle's lamp, target and what stands in its light). A `use` step with `lock` marks the cells of
## the doorway it opens. A talk step needs no mark.
@export var step_marks: Dictionary = {}
## What runs along the map's `<` `>` tracks (QuestLog.HAZARD_LOOKS).
@export var hazard_look: String = ""
## What to do here, in one line: under the arrival title and over the intro.
@export var goal: String = ""
## Tree kinds (TREE_KINDS) for '^' and '&'. An outdoor map with `trees` also grows them along the tops of its
## border walls, so its edge is the start of a wood, not a hedge.
@export var trees: Array[StringName] = []
@export var orchard: Array[StringName] = []
## Text file of what the ground is made of, cell by cell, the same size as `rows_file` (GROUND: ploughed
## earth, crops, stubble, a yard...). Looks only.
@export_file("*.txt") var ground_file: String = ""
## Roads and tracks: [{points: [Vector2i...], width (1 = a footpath, 3 = a cart road)}]. They replace the trodden
## path an outdoor set would draw from the start to the exit.
@export var roads: Array[Dictionary] = []
## Named places. Indoors: [{name, rect}], a room each. Outdoors the level is divided up between them: [{name, line (what
## it is, in a few words), at (a cell in the middle of it), trees (TREE_KINDS that grow there)}], and `places_file` says
## which cell is whose. The name comes up the first time someone walks in (PlaceTitle); the map tints and names them all.
@export var places: Array[Dictionary] = []
## Text file the size of `rows_file`: each cell's index in `places`, a digit ("" = the places are rects).
@export_file("*.txt") var places_file: String = ""
## What lies between two places: [{between: [index, index], text ("Over the ford")}]. Said on the way across.
@export var crossings: Array[Dictionary] = []
## Landmarks inside the places: [{name, rect}]. Only a small name on the big map, once you've been there.
@export var spots: Array[Dictionary] = []
## The boss's arena: its cells, inside walls whose only ways in are '|' gates. Beyond it lies the exit.
@export var arena: Rect2i = Rect2i()
## Still water: '~' cells in these rects are ponds even where the set's pits are holes in the ground (Lowfield).
@export var ponds: Array[Rect2i] = []
## Narrowboats on the water (MooredBoat): [{cell, after (the quest step they cast off at), run (cells they go), dir}].
@export var boats: Array[Dictionary] = []
## Street lamps that start dark (LampRow): [{cell (a "v_lamp_off" stands there), after (the quest step that lights it)}].
@export var unlit_lamps: Array[Dictionary] = []
## Which way the map's '~' cells flow, drawn as a river; zero = still water or plain pits.
@export var river_flow: Vector2i = Vector2i.ZERO
## The river is water even where the set's pits are dry (an office floor's cable trench).
@export var river_water: bool = false
## The map's own music (SoundBank.music_path); empty = its set's track.
@export var music: StringName = &""

## place_map(), worked out once.
var _place_map := PackedByteArray()
var _place_width := 0


## The set as this map uses it: its own boss and light where it names them.
func set_for(base: BiomeDefinition) -> BiomeDefinition:
	if base == null or (boss == &"" and darkness < 0.0 and tile_art == &"" and cast.is_empty()):
		return base
	var out := base.duplicate() as BiomeDefinition
	if boss != &"":
		out.boss = load("res://data/enemies/%s.tres" % boss) as EnemyDefinition
	if darkness >= 0.0:
		out.ambient_darkness = darkness
	if tile_art != &"":
		out.tile_art = tile_art
	if not cast.is_empty():
		out.enemies = base.enemies.duplicate()
		for kind: Variant in cast:
			var path := "res://data/enemies/%s.tres" % cast[kind]
			if ResourceLoader.exists(path):  # validate() names one that doesn't
				out.enemies[StringName(str(kind))] = load(path) as EnemyDefinition
	return out


## The set this map is on, as it uses it.
func own_set() -> BiomeDefinition:
	return set_for(load("res://data/biomes/%s.tres" % biome) as BiomeDefinition)


## A short visit off another level (`side_of`).
func is_side() -> bool:
	return side_of != &""


## A place to come home to: it has gates, and the only Continuity Pods.
func is_hub() -> bool:
	return not gates.is_empty()


func gate_look() -> StringName:
	return gate_style if gate_style != &"" else StringName(SET_GATES.get(biome, &"drawer"))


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
## `spawn_at` (the cell of a Pod, or of the side door you came back through) moves the start next to it
## (CampaignState.wake_cell).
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
	var decks := {}
	var tracks: Array[Vector2i] = []
	var water: Array[Vector2i] = []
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
				"f":
					pass  # floor under somebody's feet; cells_of("f") finds them
				"o":
					out += ArenaLayout.WALL
					continue
				"*":
					plan.pods.append(cell)
				"G":
					# A hub's gates are its exits: the first stands in for the stairs (minimap, checks).
					if not src_has_exit:
						plan.stairs_cell = cell
						src_has_exit = true
				"@":
					pass  # a side place's door; side_cells() finds it
				"$":
					plan.terminal_cell = cell
				"^", "&":
					var kinds := _wood_at(cell) if ch == "^" else orchard
					plan.props.append({"kind": &"tree", "cell": cell,
						"skin": kinds[absi(hash(cell)) % kinds.size()] if not kinds.is_empty() else &"oak"})
				"|":
					_mark_gate(plan, cell)
				"=":
					decks[cell] = true
				"<":
					tracks.append(cell)
				">":
					# The latest open '<' on this row or column.
					for i in range(tracks.size() - 1, -1, -1):
						if tracks[i].y == y or tracks[i].x == x:
							plan.hazards.append({"id": "", "a": tracks[i], "b": cell, "look": hazard_look,
								"phase": float(absi(hash("%s:%s" % [id, cell])) % 100) / 100.0})
							tracks.remove_at(i)
							break
				_:
					if PROP_LEGEND.has(ch):
						plan.props.append({"kind": PROP_LEGEND[ch], "cell": cell})
					elif PACK_LEGEND.has(ch):
						fighters[cell] = PACK_LEGEND[ch]
					elif PACK_EITHER.has(ch):
						fighters[cell] = either(ch)
					elif RECORDING_MARKS.contains(ch):
						pass  # plain floor; recording_cells() finds it
					elif PASS_THROUGH.contains(ch):
						if ch == ArenaLayout.PIT:
							water.append(cell)
						out += ch
						continue
					elif step_marks.has(ch):
						if _is_lock(str(step_marks[ch])):
							out += ArenaLayout.SECRET
							_mark_lock(plan, str(step_marks[ch]), cell)
							continue
						plan.quest_cells[str(step_marks[ch])] = cell
					elif dressing.has(ch):
						plan.props.append({"kind": &"dressing", "cell": cell, "skin": StringName(dressing[ch])})
					else:
						out += ArenaLayout.VOID
						continue
			out += ArenaLayout.FLOOR
		rows.append(out)
	plan.rows = rows
	plan.boss_arena = arena
	plan.trees = trees
	if not trees.is_empty():
		for i in places.size():
			plan.place_trees.append(_kinds_in(i))
		if places_file != "":
			plan.place_map = place_map()
	plan.roads = roads
	plan.after_boss = QuestLog.after_boss(steps)
	for s: Variant in steps:
		if s is Dictionary and str(s.get("kind", "")) == "boss" and not plan.boss.is_empty():
			plan.quest_cells[str(s.id)] = plan.boss.cell
	for p in plan.props:
		if p.kind == &"dressing":
			var c: Vector2i = p.cell
			p["flip"] = c.x > 0 and c.y > 0 and rows[c.y][c.x - 1] == ArenaLayout.WALL and rows[c.y - 1][c.x] != ArenaLayout.WALL
	_finish_steps(plan)
	plan.gates = gate_cells()
	plan.waypoints.assign(plan.gates + side_cells())
	for c in [plan.npc_cell, plan.terminal_cell] + plan.pods:
		if c.x >= 0:
			plan.waypoints.append(c)
	plan.waypoints.append_array(cells_of("f"))
	for hut in huts:
		plan.buildings.append(_building(hut, rows))
	for pond in ponds:
		var wet: Array[Vector2i] = water.filter(func(c: Vector2i) -> bool: return pond.has_point(c))
		water = water.filter(func(c: Vector2i) -> bool: return not pond.has_point(c))
		plan.rivers.append({"cells": wet, "flow": Vector2i.ZERO, "water": true})
	if river_flow != Vector2i.ZERO:
		if not water.is_empty():
			_group_water(plan, water)
		_group_bridges(plan, decks)
	# A save can name a Pod this build has moved or taken away: then it's the map's own start.
	if plan.pods.has(spawn_at) or side_cells().has(spawn_at):
		_move_start(plan, spawn_at)
	_chunk_rooms(plan)
	_group_packs(plan, fighters)
	return plan


## The enemy kind a PACK_EITHER letter means here.
func either(mark: String) -> StringName:
	var set_here := own_set()
	for kind: StringName in PACK_EITHER[mark]:
		if set_here and set_here.enemies.has(kind):
			return kind
	return &"grunt"


## One more cell of a boss gate; cells side by side are one gate.
func _mark_gate(plan: FloorPlan, cell: Vector2i) -> void:
	for run: Array in plan.boss_gates:
		if run.has(cell + Vector2i.LEFT) or run.has(cell + Vector2i.UP):
			run.append(cell)
			return
	var fresh: Array[Vector2i] = [cell]
	plan.boss_gates.append(fresh)


## Every cell's place, row by row: its index in `places` + 1, or 0 for nowhere in particular.
func place_map() -> PackedByteArray:
	if not _place_map.is_empty():
		return _place_map
	var src := source_rows()
	_place_width = 0
	for row in src:
		_place_width = maxi(_place_width, row.length())
	_place_map.resize(_place_width * src.size())
	if places_file != "":
		var rows := place_rows()
		for y in mini(rows.size(), src.size()):
			for x in mini(rows[y].length(), _place_width):
				if rows[y][x] != " ":
					_place_map[y * _place_width + x] = rows[y].unicode_at(x) - 47
	else:
		for i in range(places.size() - 1, -1, -1):
			var r := (places[i].rect as Rect2i).intersection(Rect2i(0, 0, _place_width, src.size()))
			for y in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					_place_map[y * _place_width + x] = i + 1
	return _place_map


func place_rows() -> PackedStringArray:
	if places_file == "" or not FileAccess.file_exists(places_file):
		return PackedStringArray()
	return FileAccess.get_file_as_string(places_file).replace("\r", "").strip_edges(false, true).split("\n")


## Which of `places` a cell is in; -1 = none.
func place_at(cell: Vector2i) -> int:
	var all := place_map()
	var i := cell.y * _place_width + cell.x
	return all[i] - 1 if cell.x >= 0 and cell.x < _place_width and cell.y >= 0 and i < all.size() else -1


## What you cross between two places ("" = nothing worth saying).
func crossing(a: int, b: int) -> String:
	for c in crossings:
		if (c.between as Array).has(a) and (c.between as Array).has(b):
			return str(c.text)
	return ""


## Where a place's name goes on the map.
func place_middle(i: int) -> Vector2i:
	return places[i].at if places[i].has("at") else (places[i].rect as Rect2i).get_center()


func _kinds_in(place: int) -> Array[StringName]:
	var own: Array[StringName] = []
	if place >= 0:
		own.assign(places[place].get("trees", []))
	return trees if own.is_empty() else own


func _wood_at(cell: Vector2i) -> Array[StringName]:
	return _kinds_in(place_at(cell)) if places_file != "" else trees


## The ground cover's rows ([] = the set's plain floor).
func ground_rows() -> PackedStringArray:
	if ground_file == "" or not FileAccess.file_exists(ground_file):
		return PackedStringArray()
	return FileAccess.get_file_as_string(ground_file).replace("\r", "").split("\n")


static func _building(inside: Rect2i, rows: PackedStringArray) -> Dictionary:
	var walls: Array[Vector2i] = []
	var door: Array[Vector2i] = []
	var ring := inside.grow(1)
	for y in range(ring.position.y, ring.end.y):
		for x in range(ring.position.x, ring.end.x):
			var c := Vector2i(x, y)
			if rows[y][x] == ArenaLayout.WALL:
				walls.append(c)
			elif not inside.has_point(c):
				door.append(c)
	return {"rect": inside, "walls": walls, "door": door}


## Problems with the authored map (empty = fine): its file, marks, band, and the plan's own validation.
func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if id == &"":
		errors.append("campaign map has no id")
	if biome == &"":
		errors.append("%s: no biome" % id)
	if music != &"" and not SoundBank.has_music(music):
		errors.append("%s: no music called %s (audio/music.py)" % [id, music])
	if tile_art != &"" and not SpriteMeta.TILESETS.has(tile_art):
		errors.append("%s: unknown tile_art '%s'" % [id, tile_art])
	if level_min < 1 or level_max < level_min:
		errors.append("%s: bad level band %d-%d" % [id, level_min, level_max])
	var src := source_rows()
	if src.is_empty():
		errors.append("%s: no rows (%s)" % [id, rows_file])
		return errors
	errors.append_array(_validate_land(src))
	var counts := {}
	for row in src:
		for ch in row:
			if not (PASS_THROUGH.contains(ch) or MARKS.contains(ch) or PACK_LEGEND.has(ch) or PACK_EITHER.has(ch) or dressing.has(ch) or step_marks.has(ch)):
				errors.append("%s: unknown map char '%s'" % [id, ch])
				return errors
			counts[ch] = int(counts.get(ch, 0)) + 1
	for mark: String in dressing:
		if PASS_THROUGH.contains(mark) or MARKS.contains(mark) or PACK_LEGEND.has(mark) or not counts.has(mark):
			errors.append("%s: dressing '%s' is already a map mark, or isn't on the map" % [id, mark])
		if not SpriteMeta.PROPS.has(StringName(dressing[mark])):
			errors.append("%s: dressing '%s' is not a SpriteMeta.PROPS sprite" % [id, dressing[mark]])
	errors.append_array(_validate_steps(counts))
	for t in terraces:
		for y in range(t.position.y, t.end.y):
			for x in range(t.position.x, t.end.x):
				if y >= src.size() or x >= src[y].length() or not src[y][x] in "#^":
					errors.append("%s: the terrace %s isn't solid at %d,%d" % [id, t, x, y])
					return errors
	for boat in boats:
		var at: Vector2i = boat.get("cell", Vector2i(-1, -1))
		if at.y < 0 or at.y >= src.size() or at.x < 0 or at.x >= src[at.y].length() or src[at.y][at.x] != ArenaLayout.PIT:
			errors.append("%s: the boat at %s isn't on the water" % [id, at])
		if steps.find_custom(func(s: Dictionary) -> bool: return str(s.get("id", "")) == str(boat.get("after", ""))) < 0:
			errors.append("%s: the boat at %s waits for a step that isn't there" % [id, at])
	for lamp in unlit_lamps:
		var at: Vector2i = lamp.get("cell", Vector2i(-1, -1))
		if at.y < 0 or at.y >= src.size() or at.x < 0 or at.x >= src[at.y].length() or str(dressing.get(src[at.y][at.x], "")) != "v_lamp_off":
			errors.append("%s: there is no dark lamp at %s" % [id, at])
		if steps.find_custom(func(s: Dictionary) -> bool: return str(s.get("id", "")) == str(lamp.get("after", ""))) < 0:
			errors.append("%s: the lamp at %s waits for a step that isn't there" % [id, at])
	if int(counts.get("S", 0)) != 1:
		errors.append("%s: needs exactly one 'S' (has %d)" % [id, int(counts.get("S", 0))])
	var exits := int(counts.get("X", 0))
	if exits > 1 or (exits == 0 and gates.is_empty()):
		errors.append("%s: needs exactly one 'X' (has %d)" % [id, exits])
	if int(counts.get("G", 0)) != gates.size():
		errors.append("%s: %d gate marks 'G' for %d gates" % [id, int(counts.get("G", 0)), gates.size()])
	if int(counts.get("*", 0)) > 0 and gates.is_empty():
		errors.append("%s: Continuity Pods ('*') are for hubs (a map with gates)" % id)
	if int(counts.get("@", 0)) != sides.size():
		errors.append("%s: %d marks '@' for %d side places" % [id, int(counts.get("@", 0)), sides.size()])
	if is_side() and (next_map != side_of or not gates.is_empty() or not unlocks.is_empty() or not sides.is_empty()):
		errors.append("%s: a side place leads back to %s and nowhere else" % [id, side_of])
	errors.append_array(_validate_cast())
	if gate_style != &"" and not GATE_STYLES.has(gate_style):
		errors.append("%s: gate_style must be one of %s" % [id, GATE_STYLES])
	for mark: String in ["B", "?", "n"]:
		if int(counts.get(mark, 0)) > 1:
			errors.append("%s: at most one '%s'" % [id, mark])
	if int(counts.get("f", 0)) != folk.size():
		errors.append("%s: %d marks 'f' for %d folk" % [id, int(counts.get("f", 0)), folk.size()])
	for who: Dictionary in folk + ([npc] if not npc.is_empty() else []):
		errors.append_array(_validate_person(who))
	if int(counts.get("o", 0)) != (1 if landmark != &"" else 0) or (landmark != &"" and not LANDMARKS.has(landmark)):
		errors.append("%s: one 'o' for a landmark (one of %s), none without" % [id, LANDMARKS])
	if boss != &"" and (int(counts.get("B", 0)) != 1 or not ResourceLoader.exists("res://data/enemies/%s.tres" % boss)):
		errors.append("%s: boss '%s' needs a 'B' and an enemy file" % [id, boss])
	for line: Variant in intro:
		if not (line is Dictionary) or str(line.get("speaker", "")) == "" or str(line.get("text", "")) == "":
			errors.append("%s: an intro line needs a speaker and text" % id)
		elif str(line.text).length() > 200:
			errors.append("%s: intro line over 200 characters" % id)
	for from: String in outros:
		errors.append_array(_validate_person({"label": "homecoming " + from, "outfit": "intern", "lines": outros[from]}))
		if not gates.has(StringName(from)):
			errors.append("%s: homecoming from '%s', which isn't one of its gates" % [id, from])
	if int(counts.get("=", 0)) > 0 and river_flow == Vector2i.ZERO:
		errors.append("%s: bridges need a river_flow" % id)
	if (int(counts.get("|", 0)) > 0) != arena.has_area() or (arena.has_area() and int(counts.get("B", 0)) != 1):
		errors.append("%s: an arena needs its rect, a '|' gate and a 'B'" % id)
	if int(counts.get("^", 0)) > 0 and trees.is_empty() or int(counts.get("&", 0)) > 0 and orchard.is_empty():
		errors.append("%s: '^' needs `trees`, '&' needs `orchard`" % id)
	for i in RECORDING_MARKS.length():
		var want := 1 if i < recordings.size() else 0
		if int(counts.get(RECORDING_MARKS[i], 0)) != want:
			errors.append("%s: recording mark '%s' must appear %d time(s)" % [id, RECORDING_MARKS[i], want])
	for r in recordings:
		if str(r.get("label", "")) == "" or not r.get("lines") is Array or (r.lines as Array).is_empty():
			errors.append("%s: a recording needs a label and lines" % id)
			continue
		for line: Variant in r.lines:
			if not line is Dictionary or str(line.get("speaker", "")) == "" or str(line.get("text", "")) == "" or str(line.text).length() > 200:
				errors.append("%s: recording '%s' has a bad line" % [id, r.label])
	if not errors.is_empty():
		return errors
	var plan := to_plan()
	errors.append_array(_validate_tracks(plan, int(counts.get("<", 0)), int(counts.get(">", 0))))
	for e in plan.validate():
		errors.append("%s: %s" % [id, e])
	if arena.has_area() and FloorPlan._reachable(plan.layout(), plan.start_cell, plan.arena_cells()).has(plan.stairs_cell):
		errors.append("%s: the exit can be reached without going through the boss" % id)
	return errors


## A level's own creatures: known ones, a grunt among them, and no two that fight the same way (as on a set).
func _validate_cast() -> PackedStringArray:
	var errors := PackedStringArray()
	if cast.is_empty():
		return errors
	for kind: Variant in cast:
		if not ResourceLoader.exists("res://data/enemies/%s.tres" % cast[kind]):
			errors.append("%s: cast '%s': there is no enemy '%s'" % [id, kind, cast[kind]])
	if not errors.is_empty():
		return errors
	var here := own_set()
	if not here.enemies.has(&"grunt"):
		errors.append("%s: the cast has no grunt" % id)
	var styles := {}
	var used := fighters_here()
	for kind: StringName in used:
		var def := here.enemies.get(kind) as EnemyDefinition
		if def == null:
			errors.append("%s: nobody here is a '%s'" % [id, kind])
		elif styles.has(def.attack_style):
			errors.append("%s: %s and %s both fight by '%s'" % [id, def.id, styles[def.attack_style], def.attack_style])
		else:
			styles[def.attack_style] = def.id
	return errors


## The enemy kinds the map's pack letters stand for.
func fighters_here() -> Array[StringName]:
	var out: Array[StringName] = []
	for row in source_rows():
		for ch in row:
			var kind: StringName = PACK_LEGEND[ch] if PACK_LEGEND.has(ch) else either(ch) if PACK_EITHER.has(ch) else &""
			if kind != &"" and not out.has(kind):
				out.append(kind)
	return out


## The scenery's own rules: known trees and ground, roads and places inside the map.
func _validate_land(src: PackedStringArray) -> PackedStringArray:
	var errors := PackedStringArray()
	for kind in trees + orchard:
		if not TREE_KINDS.has(kind):
			errors.append("%s: unknown tree '%s'" % [id, kind])
	var ground := ground_rows()
	if ground_file != "" and ground.size() < src.size():
		errors.append("%s: the ground file needs a row for every map row" % id)
	for row in ground:
		for ch in row:
			if ch != " " and not GROUND.has(ch):
				errors.append("%s: unknown ground '%s'" % [id, ch])
				return errors
	for road in roads:
		if not road.get("points") is Array or (road.points as Array).size() < 2 or float(road.get("width", 0.0)) <= 0.0:
			errors.append("%s: a road needs two or more points and a width" % id)
	for spot in spots:
		if str(spot.get("name", "")) == "" or not spot.get("rect") is Rect2i:
			errors.append("%s: a landmark needs a name and a rect" % id)
	for place in places:
		if str(place.get("name", "")) == "":
			errors.append("%s: a place needs a name" % id)
		if places_file == "":
			if not place.get("rect") is Rect2i:
				errors.append("%s: %s needs a rect (or the map a places file)" % [id, place.get("name", "")])
			continue
		if str(place.get("line", "")) == "" or not place.get("at") is Vector2i:
			errors.append("%s: %s needs a line and a middle" % [id, place.get("name", "")])
		for kind: Variant in place.get("trees", []):
			if not TREE_KINDS.has(StringName(str(kind))):
				errors.append("%s: %s: unknown tree '%s'" % [id, place.get("name", ""), kind])
	if places_file != "":
		var rows := place_rows()
		if rows.size() != src.size():
			errors.append("%s: the places file needs a row for every map row" % id)
		for row in rows:
			for ch in row:
				if ch != " " and (not ch.is_valid_int() or int(ch) >= places.size()):
					errors.append("%s: no place '%s'" % [id, ch])
					return errors
	for c in crossings:
		var pair: Array = c.get("between", [])
		if pair.size() != 2 or str(c.get("text", "")) == "" or int(pair.min()) < 0 or int(pair.max()) >= places.size():
			errors.append("%s: a crossing needs two places and a text" % id)
	return errors


func _validate_person(who: Dictionary) -> PackedStringArray:
	var errors := PackedStringArray()
	var label := str(who.get("label", ""))
	if label == "" or not who.get("lines") is Array or (who.lines as Array).is_empty():
		errors.append("%s: someone here needs a label and lines" % id)
		return errors
	if who.has("sprite"):
		if not SpriteMeta.PROPS.has(StringName(str(who.sprite))):
			errors.append("%s: %s's sprite '%s' is not in SpriteMeta.PROPS" % [id, label, who.sprite])
	elif not StoryBook.NPC_OUTFITS.has(str(who.get("outfit", "intern"))):
		errors.append("%s: %s's outfit must be one of %s" % [id, label, StoryBook.NPC_OUTFITS])
	for line: Variant in who.lines:
		if not line is Dictionary or str(line.get("speaker", "")) == "" or str(line.get("text", "")) == "" or str(line.text).length() > 200:
			errors.append("%s: %s has a bad line" % [id, label])
		elif str(line.get("look", "")) != "" and not StoryBook.has_portrait(str(line.look)):
			errors.append("%s: %s: unknown look '%s'" % [id, label, line.look])
	return errors


func _is_lock(key: String) -> bool:
	for s: Variant in steps:
		if s is Dictionary and str(s.get("id", "")) == key and bool(s.get("lock", false)):
			return true
	return false


## One more cell of a locked doorway (QuestLock); touching cells are one doorway.
func _mark_lock(plan: FloorPlan, key: String, cell: Vector2i) -> void:
	for l in plan.locks:
		if str(l.id) == key:
			for run: Array in l.runs:
				for c: Vector2i in run:
					if absi(c.x - cell.x) + absi(c.y - cell.y) == 1:
						run.append(cell)
						return
			(l.runs as Array).append([cell])
			return
	plan.locks.append({"id": key, "room": -1, "runs": [[cell]], "approach": cell})


## Once the rows are in: where you stand to open each lock, the ground each push puzzle's crates may use, and
## where a talk step sends you.
func _finish_steps(plan: FloorPlan) -> void:
	if steps.is_empty():
		return
	var lay := ArenaLayout.new(plan.rows)
	var solid := {}
	for p: Dictionary in plan.props:
		solid[p.cell] = true
	for c in plan.pods:
		solid[c] = true
	var shut := {}
	for l in plan.locks:
		for run: Array in l.runs:
			for c: Vector2i in run:
				shut[c] = true
	var near_side := FloorPlan._reachable(lay, plan.start_cell, shut.merged(solid))
	for l in plan.locks:
		for c: Vector2i in l.runs[0]:
			for d in CratePuzzle.DIRS:
				if near_side.has(c + d) and not near_side.has(l.approach):
					l.approach = c + d
		plan.quest_cells[l.id] = l.approach
	for s: Variant in steps:
		if not s is Dictionary:
			continue
		var kind := str(s.get("kind", ""))
		var asked := folk.find_custom(func(f: Dictionary) -> bool: return str(f.get("label", "")) == str(s.get("who", "")))
		if kind == "talk" and asked >= 0:
			plan.quest_cells[str(s.id)] = cells_of("f")[asked]
		if kind == "talk" and plan.npc_cell.x >= 0 and not plan.quest_cells.has(str(s.id)):
			plan.quest_cells[str(s.id)] = plan.npc_cell
		if kind != "push" and not plan.quest_cells.has("%s@blocker" % s.id):
			continue
		var used: Array[Vector2i] = []
		for key in QuestLog.cell_keys(s):
			if plan.quest_cells.has(key):
				used.append(plan.quest_cells[key])
		if not used.is_empty():
			var mine := {}
			for c in used:
				mine[c] = true
			var is_open := func(c: Vector2i) -> bool:
				return lay.is_walkable(c) and not lay.is_door(c) and not solid.has(c) and c != plan.start_cell and c != plan.stairs_cell \
					and c != plan.npc_cell and c != plan.terminal_cell and (mine.has(c) or not plan.quest_cells.values().has(c))
			if kind == "push":
				plan.quest_areas[str(s.id)] = CratePuzzle.area_in(CratePuzzle.rect_round(used, 2), is_open)
			else:
				plan.quest_areas[str(s.id)] = CratePuzzle.blocker_area(plan.quest_cells["%s@blocker" % s.id], used, is_open)


## The quest's steps are sound, every thing they need is marked once, and the puzzles can be solved as laid out.
func _validate_steps(counts: Dictionary) -> PackedStringArray:
	var errors := PackedStringArray()
	if steps.is_empty() and step_marks.is_empty():
		return errors
	errors.append_array(QuestLog.validate(steps, true, false, String(id), true))
	if not errors.is_empty():
		return errors
	var wanted := {}
	for s: Dictionary in steps:
		for key in QuestLog.cell_keys(s):
			wanted[key] = s
		for line: Variant in s.get("dialogue", []):
			if not (line is Dictionary) or str(line.get("speaker", "")) == "" or str(line.get("text", "")) == "" or str(line.text).length() > 200:
				errors.append("%s step %s: a dialogue line needs a speaker and at most 200 characters" % [id, s.id])
	for mark: String in step_marks:
		var key := str(step_marks[mark])
		if PASS_THROUGH.contains(mark) or MARKS.contains(mark) or PACK_LEGEND.has(mark) or dressing.has(mark):
			errors.append("%s: step mark '%s' is already a map mark" % [id, mark])
		if not wanted.has(key):
			errors.append("%s: step mark '%s' is for '%s', which no step uses" % [id, mark, key])
		elif int(counts.get(mark, 0)) != 1 and not _is_lock(key):
			errors.append("%s: step mark '%s' (%s) must be on the map once" % [id, mark, key])
	var plan := to_plan()
	for key: String in wanted:
		if not plan.quest_cells.has(key):
			errors.append("%s: nothing on the map is marked '%s'" % [id, key])
	if not errors.is_empty():
		return errors
	var lay := plan.layout()
	for s: Dictionary in steps:
		var parts := QuestLog.part_cells(s, plan.quest_cells)
		if str(s.kind) == "push":
			var pads: Array[Vector2i] = []
			for i in parts.size():
				pads.append(plan.quest_cells["%s@%d" % [s.id, i]])
			var board := CratePuzzle.create(parts, pads, plan.quest_areas[str(s.id)])
			for i in parts.size():
				if not board.area.has(parts[i]) or not board.area.has(pads[i]):
					errors.append("%s step %s: crate %d and its plate need clear floor all round them" % [id, s.id, i])
				elif parts[i] == pads[i]:
					errors.append("%s step %s: crate %d starts on its plate" % [id, s.id, i])
			if errors.is_empty() and not board.solvable():
				errors.append("%s step %s: the crates can't all be pushed to their plates" % [id, s.id])
		elif str(s.kind) == "beam":
			var lamp: Vector2i = plan.quest_cells["%s@lamp" % s.id]
			var eye: Vector2i = plan.quest_cells["%s@eye" % s.id]
			var beam := BeamPuzzle.create(lamp, parts, eye)
			if plan.quest_cells.has("%s@blocker" % s.id):
				var path := BeamPuzzle.path_cells(lamp, parts, eye)
				beam.blocker = CratePuzzle.create_blocker(plan.quest_cells["%s@blocker" % s.id], plan.quest_areas[str(s.id)], path)
				if not path.has(beam.blocker.crates[0]) or not beam.blocker.area.has(beam.blocker.crates[0]) or not beam.blocker.solvable():
					errors.append("%s step %s: the blocker has to stand in the light, with clear floor to shove it off to" % [id, s.id])
			beam.finish()
			if beam.answer.is_empty() or not beam.trace(func(c: Vector2i) -> bool: return lay.is_walkable(c) or lay.is_pit(c)).hit:
				errors.append("%s step %s: lamp, mirrors and target must line up corner by corner with no wall between" % [id, s.id])
			for p: Dictionary in plan.props:
				if BeamPuzzle.path_cells(lamp, parts, eye).has(p.cell):
					errors.append("%s step %s: something stands in the light at %s" % [id, s.id, p.cell])
	return errors


## Every `<` pairs with a `>` on its row or column, over open floor, with a look for what runs there.
func _validate_tracks(plan: FloorPlan, starts: int, ends: int) -> PackedStringArray:
	var errors := PackedStringArray()
	if starts != plan.hazards.size() or ends != plan.hazards.size():
		errors.append("%s: every '<' needs a '>' on its row or column" % id)
	if starts > 0 and not QuestLog.HAZARD_LOOKS.has(hazard_look):
		errors.append("%s: hazard_look must be one of %s" % [id, QuestLog.HAZARD_LOOKS])
	var solid := {}
	for p: Dictionary in plan.props:
		solid[p.cell] = true
	for c in plan.pods:
		solid[c] = true
	for h: Dictionary in plan.hazards:
		var along := ((h.b as Vector2i) - (h.a as Vector2i)).sign()
		for i in maxi((h.b as Vector2i).x - (h.a as Vector2i).x, (h.b as Vector2i).y - (h.a as Vector2i).y) + 1:
			var c := (h.a as Vector2i) + along * i
			if plan.rows[c.y][c.x] != ArenaLayout.FLOOR or solid.has(c):
				errors.append("%s: a hazard track is blocked at %s" % [id, c])
				break
	return errors


## Where each recording lies: cell i plays recordings[i].
func recording_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	out.resize(recordings.size())
	var src := source_rows()
	for y in src.size():
		for x in src[y].length():
			var i := RECORDING_MARKS.find(src[y][x])
			if i >= 0 and i < out.size():
				out[i] = Vector2i(x, y)
	return out


## The hub's gate cells, in reading order (gate i leads to gates[i]).
func gate_cells() -> Array[Vector2i]:
	return cells_of("G")


## The doors to the side places, in reading order (door i leads to sides[i]).
func side_cells() -> Array[Vector2i]:
	return cells_of("@")


## Every cell with a mark, in reading order.
func cells_of(mark: String) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var src := source_rows()
	for y in src.size():
		for x in src[y].length():
			if src[y][x] == mark:
				out.append(Vector2i(x, y))
	return out


## Starts the party beside a Pod or a side door instead of at S: the nearest free floor cell to it.
func _move_start(plan: FloorPlan, near: Vector2i) -> void:
	var lay := ArenaLayout.new(plan.rows)
	var taken := {}
	for p: Dictionary in plan.props:
		taken[p.cell] = true
	for c in plan.pods + side_cells():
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


## Each connected patch of '=' is one bridge, walked across the river's flow.
## The map's water: all one river along `river_flow`, except narrow races running off it the other way (the Pumping
## Station's), which flow down their own length.
func _group_water(plan: FloorPlan, water: Array[Vector2i]) -> void:
	var left := {}
	for c in water:
		left[c] = true
	var river: Array[Vector2i] = []
	for first in water:
		if not left.has(first):
			continue
		var body := _flood(left, first)
		var box := Rect2i(first, Vector2i.ONE)
		for c in body:
			box = box.merge(Rect2i(c, Vector2i.ONE))
		var along := box.size.x if river_flow.x != 0 else box.size.y
		var over := box.size.y if river_flow.x != 0 else box.size.x
		if over >= along * 3:
			plan.rivers.append({"cells": body, "flow": Vector2i(river_flow.y, river_flow.x).abs(), "water": river_water})
		else:
			river.append_array(body)
	if not river.is_empty():
		plan.rivers.push_front({"cells": river, "flow": river_flow, "water": river_water})


## Takes the cells joined to `first` (side by side) out of `left` and returns them.
static func _flood(left: Dictionary, first: Vector2i) -> Array[Vector2i]:
	var cells: Array[Vector2i] = []
	var frontier: Array[Vector2i] = [first]
	left.erase(first)
	while not frontier.is_empty():
		var c: Vector2i = frontier.pop_back()
		cells.append(c)
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if left.has(c + d):
				left.erase(c + d)
				frontier.append(c + d)
	return cells


## Each patch of planks is one bridge, walked over away from the water at its ends.
func _group_bridges(plan: FloorPlan, decks: Dictionary) -> void:
	var lay := ArenaLayout.new(plan.rows)
	var left := decks.duplicate()
	for first: Vector2i in decks:
		if not left.has(first):
			continue
		var cells := _flood(left, first)
		var across := Vector2i(0, 1) if river_flow.x != 0 else Vector2i(1, 0)
		if cells.any(func(c: Vector2i) -> bool: return lay.is_pit(c + across) or lay.is_pit(c - across)):
			across = Vector2i(across.y, across.x)
		plan.bridges.append({"cells": cells, "across": across})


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
