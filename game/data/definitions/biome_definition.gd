class_name BiomeDefinition
extends Resource
## Everything the floor generator needs to know about one biome: rooms, encounters, size, props.
## Pure data; numbers here are what designers tune (see GAME_DESIGN §7 and §9).

const SCENE_MAX := 6
const LAYOUT_STYLES: Array[String] = ["dungeon", "caverns", "open_plan", "manor", "wilds"]
const EXIT_STYLES: Array[String] = ["stairs", "ladder", "door"]
## What the exits are made of and called (Stairs.THEMES): an office stairwell, a sewer manhole,
## the manor's cellar steps and servants' door, crypt steps.
const EXIT_THEMES: Array[String] = ["office", "sewer", "manor", "crypt"]

@export var id: StringName = &""
@export var display_name: String = ""
## The set's music (SoundBank.music_path): an explore loop and a fight layer in assets/audio/music,
## made by audio/music.py. Every set has its own.
@export var music: StringName = &""
## System AI intro read out the first time a season enters this biome.
@export_multiline var blurb: String = ""
@export var prefabs: Array[RoomPrefab] = []

@export_group("Palette")
## Placeholder tile colours (ArenaTiles): floor A/B/C (C is the rare accent), wall top/left/right,
## pit deep/edge.
@export var floor_colors: PackedColorArray = PackedColorArray([Color("3d4650"), Color("394149"), Color("37452f")])
@export var wall_colors: PackedColorArray = PackedColorArray([Color("6b5d52"), Color("4a3f37"), Color("3a312b")])
@export var pit_colors: PackedColorArray = PackedColorArray([Color(0.02, 0.05, 0.04), Color(0.1, 0.18, 0.12)])
## Painted tile sheet (SpriteMeta.TILESETS, from art/make_slice.py); empty = the placeholder colours.
@export var tile_art: StringName = &""
## Painted floor decoration (FloorDecor.KINDS): "" none, "rug", "evac_arrows", "tape_marks".
@export var floor_decor: StringName = &""
## Breakable kind -> prop sprite (SpriteMeta.PROPS) that replaces its code-drawn look in this biome,
## e.g. {&"crate": &"dust_sheet"}.
@export var prop_skins: Dictionary = {}
## What a LightMap lamp looks like on a dark floor: "work_light" (code-drawn), or a prop sprite with
## flames ("candelabra", "candles").
@export var lamp_style: StringName = &"work_light"

@export_group("Layout")
## How the floor is put together (FloorGenerator): "dungeon" rooms joined by corridors; "caverns"
## the same, eroded into organic caves with rock columns (open); "open_plan" one open floor with
## partitions and some walled rooms entered through gaps (buildings in a hall); "manor" rooms that
## fill their space and share thick walls, joined by doorways (very closed).
@export_enum("dungeon", "caverns", "open_plan", "manor", "wilds") var layout_style: String = "dungeon"
## What fills an open_plan floor between its rooms: "cubicles" (office banks: a partition spine, short
## partitions and desks) or "racking" (warehouse aisles: a spine lined with shelving on both sides, in
## tidy long rows; the desk prop is skinned as a pallet rack by prop_skins).
@export_enum("cubicles", "racking") var open_plan_banks: String = "cubicles"
## Every wall keeps square corners (no free-form slopes or rounding): built interiors, like the Manor.
@export var square_walls: bool = false
## Floor size in cells at depth 1, and growth per extra depth.
@export var base_size: Vector2i = Vector2i(56, 56)
@export var size_per_depth: Vector2i = Vector2i(4, 4)
## BSP leaves are split until no side is longer than this.
@export var max_leaf: int = 22
@export var min_leaf: int = 11
## Chance that a plain combat room uses a handcrafted prefab instead of a procedural room.
@export_range(0.0, 1.0) var prefab_chance: float = 0.7
## Extra corridors beyond the spanning tree, as a fraction of rooms (loops make floors less linear).
@export_range(0.0, 1.0) var loop_fraction: float = 0.25

## How this set's floors are left: "door" (a fire exit), "ladder" or "stairs" (up or down, see
## elevation). One is picked per floor from the list.
@export var exit_styles: PackedStringArray = PackedStringArray(["stairs"])
## The exits' look and names (EXIT_THEMES), so a manor isn't left by an office fire door.
@export_enum("office", "sewer", "manor", "crypt") var exit_theme: String = "office"
## Where this set sits in the world, relative to the others (higher = further up): the sewers are
## under the office, the ossuary under the manor. An exit leads toward the next floor's set, so
## leaving the sewers for the office is a way UP (StoryBook.exit_goes_up; playtest 2026-12-07).
@export_range(-5, 5) var elevation: int = 0
## Outdoor sets (`wilds`): clumps of tall grass per 100 open cells. Tall grass is soft cover: it
## blocks sight (yours and the enemies') but not movement; enemies right next to you still see you.
@export_range(0.0, 5.0) var soft_cover: float = 0.0
## What the tall grass looks like: transparent = the first floor colour (wheat isn't).
@export var cover_color: Color = Color(0, 0, 0, 0)
## Outdoor (`wilds`) sets: lone trees become clipped topiary standing in rows on a grid (a kept
## garden like the Grounds) instead of scattered at random (a wood).
@export var tidy_trees: bool = false
## What plain (procedural) rooms are dressed as, so each reads as somewhere: {id, wall: [sprites stood in
## runs against the back walls], centre: [sprites out on the floor], run: how many centre pieces join up}
## (SpriteMeta.PROPS sprites, art/dressing_art.py). One theme per room (FloorGenerator._dress_rooms).
@export var themes: Array[Dictionary] = []
## A theme can be arranged instead (Gravemark's houses, where somebody chose where things go): {id, dressing, walls,
## groups}. `walls` are symmetrical patterns ("2.1.2"), the longest that fits is centred on each stretch of back wall;
## `groups` are drawn like scenes and stand in the middle of the room, on its rug. `dressing` can say which way a
## piece looks ("m_armchair:s", RoomPrefab.look_of), so chairs face the table (FloorGenerator._arrange_room).
## Little scenes for the wide bare stretches between rooms (open plans, lawns, clearings): {id, rows, dressing}, drawn like a
## RoomPrefab ('.' floor, digits for the pieces in `dressing`), at most SCENE_MAX cells a side. Somebody was here: a card
## table, a leaving party, a half-built wall (FloorGenerator._fill_bare_ground).
@export var scenes: Array[Dictionary] = []
## What stands along the back walls of the boss's arena, from the middle outwards, in matching pairs (SpriteMeta.PROPS
## sprites): whose room it is, before the boss says so (FloorGenerator._dress_arena).
@export var arena: Array[StringName] = []
## Outdoor sets (`wilds`): small roofed buildings per floor (FloorPlan.buildings). The roof hides the
## inside until a player walks in through the door.
@export_range(0, 4) var buildings: int = 0
## The roof's look (Roof.STYLES).
@export_enum("slate", "thatch", "tin", "city") var roof_style: String = "slate"
## Ambient light on this set, overriding the show's darkness (LightMap): -1 = the show's own,
## 0 = full daylight, 0.3 = dusk, 0.6 = night. Outdoor sets pick their time of day here.
@export_range(-1.0, 0.9) var ambient_darkness: float = -1.0
## A city at night in the rain (NightLight): cold and dim, with warm pools round every lamp and lit window, instead of
## the flat blue wash dark floors get.
@export var gaslight := false
## Rivers per floor (the Sewers): a 2-wide channel of sludge from one edge of the map to the other,
## with a walkway on each bank and bridges where the old routes crossed it (FloorGenerator._run_rivers).
## Not for the `wilds` or `open_plan` layouts.
@export_range(0, 2) var rivers: int = 0
## Pits are channels cut into the paving (the Sewers): a kerb along every edge and a brick side down to the
## sludge, drawn by ChannelRim, and an Outfall where a river comes out of a wall.
@export var sunken_channels: bool = false

@export_group("Encounters")
## Enemy kind -> EnemyDefinition (its budget_cost is what packs spend).
@export var enemies: Dictionary = {}
## Pack templates: {"enemies": {id: count}, "weight": float, "min_depth": int}.
@export var packs: Array[Dictionary] = []
@export var budget_base: int = 26
@export var budget_per_depth: int = 6
## No pack anchor closer than this to the player start (cells), so the floor opens calmly.
@export var safe_radius: int = 9
## Guards the stairs on the season's final floor (behavior "boss").
@export var boss: EnemyDefinition
## Encounter budget multiplier on the boss floor (the boss is the main event).
@export_range(0.0, 1.0) var boss_floor_budget: float = 0.6

@export_group("Props")
@export_range(0.0, 1.0) var crate_marker_chance: float = 0.4
## A barrel (PropRules.BARRELS) that stands in for some of this set's crates, and how many.
@export var barrel: StringName = &""
@export_range(0.0, 1.0) var barrel_chance: float = 0.4
@export_range(0.0, 1.0) var trap_marker_chance: float = 0.8
## The set's floor trap (TrapStyles.STYLES): waiver plates in offices, steam grates in the Sewers, a
## mantrap on the Grounds.
@export var trap_style: StringName = &"waiver"
## Random traps per procedural room = depth * this (rounded down, at most 2).
@export var traps_per_depth: float = 0.5
## Moving hazards on ordinary floors (Matt, 2026-12-20: "hazards outside quests"): how this set's
## MovingHazard looks (QuestLog.HAZARD_LOOKS; "" = none) and how many sweep its combat rooms per floor,
## from floor 2 on (floor 1 stays clean), one more from floor 4.
@export var hazard_look: String = ""
@export_range(0, 3) var hazards_per_floor: int = 0
## Chance that a dead-end vault is hidden behind a cracked, destructible wall.
@export_range(0.0, 1.0) var secret_room_chance: float = 0.75


func floor_size(depth: int) -> Vector2i:
	return base_size + size_per_depth * maxi(0, depth - 1)


func budget(depth: int) -> int:
	return budget_base + budget_per_depth * maxi(0, depth - 1)


func pack_cost(pack: Dictionary) -> int:
	var cost := 0
	var members: Dictionary = pack.get("enemies", {})
	for kind: StringName in members:
		cost += enemy_cost(kind) * int(members[kind])
	return cost


func enemy_cost(kind: StringName) -> int:
	var def := enemies.get(kind) as EnemyDefinition
	return def.budget_cost if def else 0


func prefabs_with_tag(tag: String, depth: int) -> Array[RoomPrefab]:
	var out: Array[RoomPrefab] = []
	for p in prefabs:
		if p.has_tag(tag) and p.min_depth <= depth:
			out.append(p)
	return out


## Returns a list of data problems; empty means valid.
func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if not SoundBank.has_music(music):
		errors.append("%s: music '%s' has no calm/fight loops in %s" % [id, music, SoundBank.MUSIC_DIR])
	if not TrapStyles.STYLES.has(trap_style):
		errors.append("%s: unknown trap_style '%s' (TrapStyles.STYLES)" % [id, trap_style])
	if hazards_per_floor > 0 and not QuestLog.HAZARD_LOOKS.has(hazard_look):
		errors.append("%s: hazard_look '%s' isn't one of %s" % [id, hazard_look, QuestLog.HAZARD_LOOKS])
	for tag: String in ["start", "stairs", "vault", "combat"]:
		if prefabs_with_tag(tag, 1).is_empty():
			errors.append("%s: no '%s' prefab available at depth 1" % [id, tag])
	for p in prefabs:
		errors.append_array(p.validate())
		var s := p.size()
		if s.x > max_leaf - 2 or s.y > max_leaf - 2:
			errors.append("%s: prefab %s (%dx%d) can never fit a leaf (max %d)" % [id, p.id, s.x, s.y, max_leaf - 2])
	if packs.is_empty():
		errors.append("%s: no packs" % id)
	if enemies.is_empty():
		errors.append("%s: no enemies" % id)
	elif not enemies.has(&"grunt"):
		errors.append("%s: needs a 'grunt' enemy (the boss summons them)" % id)
	for kind: StringName in enemies:
		var def := enemies[kind] as EnemyDefinition
		if def == null:
			errors.append("%s: enemy '%s' is not an EnemyDefinition" % [id, kind])
		else:
			errors.append_array(def.validate())
	for pack in packs:
		var members: Dictionary = pack.get("enemies", {})
		for kind: StringName in members:
			if not enemies.has(kind):
				errors.append("%s: pack uses unknown enemy '%s'" % [id, kind])
		if pack_cost(pack) <= 0:
			errors.append("%s: pack %s has no cost" % [id, pack])
	if floor_colors.size() != 3 or wall_colors.size() != 3 or pit_colors.size() != 2:
		errors.append("%s: palette needs 3 floor, 3 wall and 2 pit colours" % id)
	if tile_art != &"" and not SpriteMeta.TILESETS.has(tile_art):
		errors.append("%s: unknown tile_art '%s'" % [id, tile_art])
	if not FloorDecor.KINDS.has(floor_decor):
		errors.append("%s: unknown floor_decor '%s'" % [id, floor_decor])
	for kind: StringName in prop_skins:
		if not FloorPlan.SOLID_PROPS.has(kind):
			errors.append("%s: prop_skins for unknown prop '%s'" % [id, kind])
		if not SpriteMeta.PROPS.has(StringName(prop_skins[kind])):
			errors.append("%s: prop_skins sprite '%s' is not in SpriteMeta.PROPS" % [id, prop_skins[kind]])
	for t in themes:
		if t.has("groups"):
			errors.append_array(_arranged_errors(t))
			continue
		if str(t.get("id", "")) == "" or (t.get("wall", []) as Array).is_empty() or (t.get("centre", []) as Array).is_empty() \
				or int(t.get("run", 0)) < 1:
			errors.append("%s: a theme needs an id, wall and centre pieces and a run: %s" % [id, t])
		for skin: Variant in (t.get("wall", []) as Array) + (t.get("centre", []) as Array):
			if not SpriteMeta.PROPS.has(StringName(skin)):
				errors.append("%s: theme %s: '%s' is not a SpriteMeta.PROPS sprite" % [id, t.get("id", ""), skin])
	for sc in scenes:
		errors.append_array(_scene_errors(sc))
	if barrel != &"" and not (PropRules.is_barrel(barrel) and SpriteMeta.PROPS.has(barrel)):
		errors.append("%s: '%s' is not a barrel" % [id, barrel])
	if arena.is_empty():
		errors.append("%s: no arena pieces for the boss's room" % id)
	for skin in arena:
		if not SpriteMeta.PROPS.has(skin):
			errors.append("%s: arena: '%s' is not a SpriteMeta.PROPS sprite" % [id, skin])
	if lamp_style != &"work_light" and not SpriteMeta.PROPS.has(lamp_style):
		errors.append("%s: lamp_style '%s' is not work_light or a SpriteMeta.PROPS sprite" % [id, lamp_style])
	if not LAYOUT_STYLES.has(layout_style):
		errors.append("%s: unknown layout_style '%s'" % [id, layout_style])
	if not ["cubicles", "racking"].has(open_plan_banks):
		errors.append("%s: unknown open_plan_banks '%s'" % [id, open_plan_banks])
	if (soft_cover > 0.0 or buildings > 0) and layout_style != "wilds":
		errors.append("%s: soft_cover and buildings are for the wilds layout" % id)
	if rivers > 0 and (layout_style == "wilds" or layout_style == "open_plan"):
		errors.append("%s: rivers are not for the %s layout" % [id, layout_style])
	if not ["slate", "thatch", "tin", "city"].has(roof_style):
		errors.append("%s: unknown roof_style '%s'" % [id, roof_style])
	for s in exit_styles:
		if not EXIT_STYLES.has(s):
			errors.append("%s: unknown exit style '%s'" % [id, s])
	if not EXIT_THEMES.has(exit_theme):
		errors.append("%s: unknown exit theme '%s'" % [id, exit_theme])
	if min_leaf * 2 > max_leaf + 1:
		errors.append("%s: min_leaf too large for max_leaf" % id)
	if boss == null:
		errors.append("%s: no boss" % id)
	else:
		errors.append_array(boss.validate())
		if boss.behavior != &"boss":
			errors.append("%s: boss %s must use the 'boss' behavior" % [id, boss.id])
	return errors


func _scene_errors(sc: Dictionary) -> PackedStringArray:
	var errors := PackedStringArray()
	var where := "%s: scene %s" % [id, sc.get("id", "?")]
	var rows: Array = sc.get("rows", [])
	var pieces: Dictionary = sc.get("dressing", {})
	if str(sc.get("id", "")) == "" or rows.is_empty() or pieces.is_empty():
		errors.append("%s needs an id, rows and dressing" % where)
		return errors
	var used := {}
	for row: String in rows:
		if row.length() != str(rows[0]).length() or row.length() > SCENE_MAX or rows.size() > SCENE_MAX:
			errors.append("%s: rows must be even and at most %d a side" % [where, SCENE_MAX])
		for ch in row:
			if ch != ".":
				used[ch] = true
				if not pieces.has(ch):
					errors.append("%s: '%s' has no entry in dressing" % [where, ch])
	for ch: String in pieces:
		if not used.has(ch):
			errors.append("%s: dressing '%s' isn't in the rows" % [where, ch])
		var wrong := RoomPrefab.entry_error(str(pieces[ch]))
		if wrong != "":
			errors.append("%s: %s" % [where, wrong])
	return errors


## An arranged theme: `walls` patterns must read the same from both ends, `groups` must fit a room and leave no
## bare cell shut in between their pieces.
func _arranged_errors(t: Dictionary) -> PackedStringArray:
	var errors := PackedStringArray()
	var where := "%s: theme %s" % [id, t.get("id", "?")]
	var pieces: Dictionary = t.get("dressing", {})
	var used := {}
	if str(t.get("id", "")) == "" or (t.groups as Array).is_empty() or not t.has("walls"):
		errors.append("%s needs an id, walls and groups" % where)
		return errors
	for pattern: String in t.walls:
		if pattern != pattern.reverse():
			errors.append("%s: wall pattern '%s' isn't symmetrical" % [where, pattern])
		for ch in pattern:
			used[ch] = true
	for rows: Array in t.groups:
		var gaps := 0
		for row: String in rows:
			if row.length() != str(rows[0]).length() or row.length() > SCENE_MAX or rows.size() > SCENE_MAX:
				errors.append("%s: group rows must be even and at most %d a side" % [where, SCENE_MAX])
				return errors
			gaps += row.count(".")
			for ch in row:
				used[ch] = true
		if _open_gaps(rows) != gaps:
			errors.append("%s: group %s shuts a bare cell in" % [where, "/".join(rows)])
	used.erase(".")
	for ch: String in used:
		if not pieces.has(ch):
			errors.append("%s: '%s' has no entry in dressing" % [where, ch])
	for ch: String in pieces:
		if not used.has(ch):
			errors.append("%s: dressing '%s' isn't used" % [where, ch])
		var wrong := RoomPrefab.entry_error(str(pieces[ch]))
		if wrong != "":
			errors.append("%s: %s" % [where, wrong])
	return errors


## How many of a group's bare cells can be walked to from outside it.
static func _open_gaps(rows: Array) -> int:
	var size := Vector2i(str(rows[0]).length(), rows.size())
	var seen := {Vector2i(-1, -1): true}
	var frontier: Array[Vector2i] = [Vector2i(-1, -1)]
	var found := 0
	while not frontier.is_empty():
		var c: Vector2i = frontier.pop_back()
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var n := c + d
			if seen.has(n) or n.x < -1 or n.y < -1 or n.x > size.x or n.y > size.y:
				continue
			var inside := Rect2i(Vector2i.ZERO, size).has_point(n)
			if inside and str(rows[n.y])[n.x] != ".":
				continue
			seen[n] = true
			found += 1 if inside else 0
			frontier.append(n)
	return found


## How dark this set's floors are (LightMap): its own ambient light, or the show's darkness.
func darkness_for(org: OrgDefinition) -> float:
	if ambient_darkness >= 0.0:
		return ambient_darkness
	return org.darkness if org else 0.0
