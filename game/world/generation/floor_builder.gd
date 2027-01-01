class_name FloorBuilder
## Scene side of generation: turns a FloorPlan into nodes (the map itself is built by ArenaMap).
## Kept separate from FloorGenerator so generation stays pure and testable.
##
## The org (optional) applies the season's difficulty ramp to every enemy by its level (each pack
## rolls one around the depth, see EnemyLevel; the boss is the floor's level). A resumed
## checkpoint skips enemies and props that were already dealt with (by spawn key / "x,y" cell key).
## Packs of two or more get a leader with the org's elite_chance (hashed from the floor seed and pack
## id, so it never shifts an RNG stream): its toughest member, promoted (EnemyBase.make_leader).

## The checkpoint's "broken" key for a floor's story prop once it's picked up (so a resume doesn't respawn it).
const STORY_KEY := "story"


## Index of the pack member that leads it, or -1 (pure; unit tested).
static func pack_leader(plan: FloorPlan, pack: Dictionary, biome: BiomeDefinition, elite_chance: float) -> int:
	var members: Array = pack.enemies
	if members.size() < 2 or elite_chance <= 0.0:
		return -1
	var roll := float(absi(hash("leader:%d:%d" % [plan.floor_seed, int(pack.id)])) % 10000) / 10000.0
	if roll >= elite_chance:
		return -1
	var best := 0
	var best_cost := -1
	for i in members.size():
		var def := biome.enemies.get(members[i].kind) as EnemyDefinition
		var cost := def.budget_cost if def else 0
		if cost > best_cost:
			best = i
			best_cost = cost
	return best


## Returns {stairs: Stairs, boss: Boss or null, green_room: GreenRoom or null, terminal: ShopTerminal or null}.
## Co-op (M7): contestants on the floor when it's built. Enemy health and pack sizes grow with it
## (PartyScaling; someone who drops in mid-floor counts from the next floor).
static var party_size := 1


static func populate(plan: FloorPlan, biome: BiomeDefinition, map: ArenaMap, world: Node2D, decals: Node2D,
		org: OrgDefinition = null, checkpoint: Dictionary = {}, story: StoryBook = null) -> Dictionary:
	var dead: Array = checkpoint.get("dead", [])
	var broken: Array = checkpoint.get("broken", [])
	# The story season makes the whole show harder (StoryBook difficulty, plus the rerun ramp).
	var season_health := (story.health_mult() if story else 1.0) * PartyScaling.health_mult(party_size)
	var season_damage := story.damage_mult() if story else 1.0
	var level_bonus := story.level_bonus() if story else 0
	var health_scale := (org.enemy_health_scale(plan.depth + level_bonus, plan.depth) if org else 1.0) * season_health
	var damage_scale := (org.enemy_damage_scale(plan.depth + level_bonus, plan.depth) if org else 1.0) * season_damage
	var out := {"stairs": null, "boss": null, "green_room": null, "terminal": null, "guild": null, "story": null}

	if biome.floor_decor != &"":
		var decor := FloorDecor.new().setup(plan, biome.floor_decor, map)
		decals.add_child(decor)
		decals.move_child(decor, 0)  # under lamp pools, traps and everything else on the floor
	if not plan.cover.is_empty():
		var grass := biome.cover_color if biome.cover_color.a > 0.0 else biome.floor_colors[0] if not biome.floor_colors.is_empty() else Color(0.25, 0.35, 0.2)
		decals.add_child(SoftCover.new().setup(plan.cover, map, grass))
	for r: Dictionary in plan.rivers:
		decals.add_child(River.new().setup(r, map, biome.pit_colors))
	if biome.sunken_channels:
		decals.add_child(ChannelRim.new().setup(plan, map))
		for r: Dictionary in plan.rivers:
			Outfall.add_to(r, map, world)
	for b: Dictionary in plan.bridges:
		decals.add_child(Bridge.new().setup(b, map))
	for b: Dictionary in plan.buildings:
		world.add_child(Roof.new().setup(b, map, biome.roof_style))

	var stairs := Stairs.new().setup(map.cell_to_world(plan.stairs_cell), plan.depth)
	stairs.final = not plan.boss.is_empty() and bool(plan.boss.get("finale", true))
	stairs.theme = biome.exit_theme
	if plan.exit_style != "":
		stairs.style = plan.exit_style
	elif not biome.exit_styles.is_empty():
		stairs.style = biome.exit_styles[absi(plan.stairs_cell.x * 7 + plan.stairs_cell.y * 13 + plan.depth) % biome.exit_styles.size()]
	if org:
		stairs.up = story.exit_goes_up(org, plan.depth) if story else StoryBook.new().exit_goes_up(org, plan.depth)
	decals.add_child(stairs)
	if stairs.style != "road":
		stairs.set_id = biome.id
		var wall := Stairs.wall_behind(map.layout, plan.stairs_cell)
		stairs.wall_offset = (map.cell_to_world(wall) - map.cell_to_world(plan.stairs_cell)) * 0.5
		world.add_child(stairs.make_doorway())
	out.stairs = stairs
	if plan.green_room >= 0:
		var room := GreenRoom.new().setup(plan.rooms[plan.green_room].rect, map)
		room.rug_center = plan.terminal_cell
		decals.add_child(room)
		var terminal := ShopTerminal.new().setup(map.cell_to_world(plan.terminal_cell))
		world.add_child(terminal)
		out.green_room = room
		out.terminal = terminal
	if plan.guild_room >= 0:
		var hall := GuildHall.new()
		hall.setup(plan.rooms[plan.guild_room].rect, map)
		hall.rug_center = plan.guild_cell
		decals.add_child(hall)
		var coach := GuildCoach.new().setup_coach(map.cell_to_world(plan.guild_cell))
		world.add_child(coach)
		hall.coach = coach
		out.guild = hall
	for f in plan.furniture:
		world.add_child(Furniture.new().setup(f.kind, f.cell, map, bool(f.get("flip", false))))
	var wood: Array[Dictionary] = plan.props.filter(func(p: Dictionary) -> bool: return p.kind == &"tree")
	if not wood.is_empty() or not plan.trees.is_empty():
		world.add_child(MapTrees.new().setup(wood, plan.trees, map, world, plan))
	for prop in plan.props:
		if broken.has(prop_key(prop.cell)):
			continue
		match prop.kind:
			&"trap":
				decals.add_child(SpikeTrap.new().setup(map.cell_to_world(prop.cell), biome.trap_style if biome else TrapStyles.DEFAULT))
			&"crate", &"chest", &"desk", &"plant", &"cooler", &"copier":
				world.add_child(Breakable.new().setup(prop.kind, prop.cell, map, world, prop_skin(biome, prop)))
			Breakable.DRESSING:
				var piece := Breakable.new().setup(prop.kind, prop.cell, map, world, prop.skin)
				piece.flip = bool(prop.get("flip", false))
				world.add_child(piece)
	if story and plan.story_cell.x >= 0 and not broken.has(STORY_KEY):
		if story.has_chapter(plan.depth):
			var prop: Dictionary = story.chapter(plan.depth).get("prop", {})
			out.story = StoryProp.new().setup(map.cell_to_world(plan.story_cell), story.org, plan.depth, prop)
			world.add_child(out.story)
	if story and plan.npc_cell.x >= 0:
		var npc := story.floor_npc(plan.depth)
		if not npc.is_empty():
			world.add_child(StoryNpc.new().setup(map.cell_to_world(plan.npc_cell), npc))
	if story and not story.steps(plan.depth).is_empty():
		out.quest = add_quest(plan, story, map, world, decals, checkpoint, org.story_box if org else -1, out.get("story", null))
	for cells in plan.doors:
		world.add_child(Door.new().setup(cells, map))
	for cells in plan.secrets:
		var wall := SecretWall.new().setup(cells, map, world)
		world.add_child(wall)
		if broken.has(wall.key()):
			wall.open_cells(false)
			wall.queue_free()
	var taken := PartyScaling.taken_cells(plan)
	for pack in plan.packs:
		var members: Array = pack.enemies
		# Co-op: the pack's extra members (keys "<pack>:x<n>", so a resume remembers which fell).
		var extras := PartyScaling.extras(pack, map.layout, party_size, taken)
		var all_members: Array = members.duplicate()
		all_members.append_array(extras)
		var level := int(pack.get("level", plan.depth)) + level_bonus
		var leader_index := pack_leader(plan, pack, biome, org.elite_chance if org else 0.0)
		var spawned: Array[EnemyBase] = []
		var leader: EnemyBase = null
		for i in all_members.size():
			var e: Dictionary = all_members[i]
			var key := "%d:%d" % [pack.id, i] if i < members.size() else "%d:x%d" % [pack.id, i - members.size()]
			if dead.has(key):
				continue
			var def := biome.enemies.get(e.kind) as EnemyDefinition
			if def == null:
				push_error("FloorBuilder: unknown enemy kind %s" % e.kind)
				continue
			var enemy := EnemyFactory.create(def, world, map, map.cell_to_world(e.cell))
			enemy.pack_id = pack.id
			enemy.spawn_key = key
			world.add_child(enemy)
			enemy.set_level(level, level - plan.depth)
			if org:
				enemy.scale_for_depth(org.enemy_health_scale(level, plan.depth) * season_health,
					org.enemy_damage_scale(level, plan.depth) * season_damage)
			enemy.pack_size = all_members.size()
			spawned.append(enemy)
			if i == leader_index:
				enemy.make_leader()
				leader = enemy
		for enemy in spawned:
			enemy.leader = leader
	if not plan.boss.is_empty() and biome.boss:
		ArenaFloor.lay(world, map, biome.boss.id, plan.boss_arena.get_center() if plan.boss_arena.has_area() else plan.boss.cell)
	if not plan.boss.is_empty() and biome.boss and not dead.has("boss"):
		var boss := EnemyFactory.create(biome.boss, world, map, map.cell_to_world(plan.boss.cell)) as Boss
		boss.spawn_key = "boss"
		boss.minion_def = biome.enemies.get(&"grunt") as EnemyDefinition
		boss.minion_scale = Vector2(health_scale, damage_scale)
		world.add_child(boss)
		boss.set_level(plan.depth + level_bonus, level_bonus)
		boss.scale_for_depth(health_scale, damage_scale)
		stairs.locked_by = boss
		out.boss = boss
		if not plan.boss_gates.is_empty():
			world.add_child(BossArena.new().setup(plan.boss_arena, plan.boss_gates, map, world, boss, biome.id))
	# The set's own moving hazards (a puzzle's are built with its quest step).
	for h: Dictionary in plan.hazards:
		if str(h.id) == "":
			add_hazard(h, plan.depth, map, world, decals)
	return out


## One MovingHazard and its painted track.
static func add_hazard(h: Dictionary, depth: int, map: ArenaMap, world: Node2D, decals: Node2D) -> void:
	var ha := map.cell_to_world(h.a)
	var hb := map.cell_to_world(h.b)
	var cells := float(((h.b as Vector2i) - (h.a as Vector2i)).length())
	decals.add_child(HazardTrack.new().setup(ha, hb, str(h.look), roundi(cells)))
	if HazardTrack.RAILS.has(str(h.look)):
		var inset := (hb - ha) / maxf(cells, 1.0) * HazardTrack.RAIL_INSET
		ha += inset
		hb -= inset
		cells -= HazardTrack.RAIL_INSET * 2.0
	world.add_child(MovingHazard.new().setup(ha, hb, cells, str(h.look), float(h.phase), 8.0 + 2.0 * depth))


## The floor's quest (docs/QUEST_PLAN.md): a QuestTracker over the chapter's steps, then each step's thing
## on the floor where the generator put it (FloorPlan.quest_cells / locks / quest_trails). Steps done
## before a resume stay done (the checkpoint's "quest").
static func add_quest(plan: FloorPlan, story: StoryBook, map: ArenaMap, world: Node2D, decals: Node2D,
		checkpoint: Dictionary, side_box: int, story_prop: Variant) -> QuestTracker:
	var tracker := QuestTracker.new().setup(story, plan.depth, checkpoint, side_box)
	world.add_child(tracker)
	add_steps(plan, story.steps(plan.depth), tracker, map, world, decals, story_prop)
	return tracker


## Each step's thing on the floor, where the plan put it. `story_prop` is what a `read` step without a
## document of its own reads.
static func add_steps(plan: FloorPlan, steps: Array, tracker: QuestTracker, map: ArenaMap, world: Node2D, decals: Node2D,
		story_prop: Variant = null, wings: StringName = &"") -> void:
	for st: Variant in steps:
		if not (st is Dictionary):
			continue
		var id := str(st.get("id", ""))
		var kind := str(st.get("kind", ""))
		var cell: Vector2i = plan.quest_cells.get(id, Vector2i(-1, -1))
		var lock := {}
		for l in plan.locks:
			if str(l.id) == id:
				lock = l
		if kind == "use" and not lock.is_empty():
			var door := QuestLock.new().setup_lock(lock.runs, lock.approach, st, map, world)
			world.add_child(door)
			tracker.positions[id] = door.approach_position
			continue
		if cell.x < 0:
			continue
		var at := map.cell_to_world(cell)
		tracker.positions[id] = at
		match kind:
			"find":
				if not tracker.log.is_done(id):
					world.add_child(QuestItem.new().setup_step(at, st))
			"use":
				var target := QuestTarget.new()
				target.setup_step(at, st)
				if plan.quest_cells.has("%s@gate" % id):
					target.gate = WinchGate.new().setup(CampaignGate.stand(map, plan.quest_cells["%s@gate" % id]).at, wings)
					GateWings.lay(wings, target.gate.position, false, world)
					world.add_child(target.gate)
				world.add_child(target)
			"sequence", "timed":
				if plan.quest_cells.has("%s@clue" % id):
					world.add_child(ClueStone.new().setup_step(map.cell_to_world(plan.quest_cells["%s@clue" % id]), st))
				var count := (st.get("parts", []) as Array).size()
				for i in count:
					var pc: Vector2i = cell if i == 0 else plan.quest_cells.get("%s#%d" % [id, i], Vector2i(-1, -1))
					if pc.x >= 0:
						world.add_child(PuzzlePart.new().setup_part(map.cell_to_world(pc), st, i))
				for h: Dictionary in plan.hazards:
					if str(h.id) == id:
						add_hazard(h, plan.depth, map, world, decals)
			"push", "beam":
				add_board(plan, st, tracker, map, world, decals)
				for h: Dictionary in plan.hazards:
					if str(h.id) == id:
						add_hazard(h, plan.depth, map, world, decals)
			"read":
				if st.get("prop", null) is Dictionary:
					if not tracker.log.is_done(id):
						world.add_child(StoryProp.new().setup_step(at, st, plan.depth))
				elif story_prop is StoryProp:
					(story_prop as StoryProp).read_step = id
					(story_prop as StoryProp).position = at
		if plan.quest_trails.has(id):
			decals.add_child(QuestTrail.new().setup(plan.quest_trails[id], id, map))


## A push puzzle's crates and plates, or a beam puzzle's lamp, mirrors and target.
static func add_board(plan: FloorPlan, st: Dictionary, tracker: QuestTracker, map: ArenaMap, world: Node2D, decals: Node2D) -> void:
	var id := str(st.id)
	var parts := QuestLog.part_cells(st, plan.quest_cells)
	if str(st.kind) == "push":
		var pads: Array[Vector2i] = []
		for i in parts.size():
			pads.append(plan.quest_cells["%s@%d" % [id, i]])
		var crates := CratePuzzle.create(parts, pads, plan.quest_areas[id])
		if tracker.log.is_done(id):
			crates.finish()
		for i in parts.size():
			decals.add_child(PushPlate.new().setup(map.cell_to_world(pads[i]), i, crates))
			world.add_child(PushCrate.new().setup_crate(st, i, crates, map))
		return
	var beam := BeamPuzzle.create(plan.quest_cells["%s@lamp" % id], parts, plan.quest_cells["%s@eye" % id], hash("%s:%d:%d" % [id, plan.floor_seed, plan.depth]))
	if plan.quest_cells.has("%s@blocker" % id):
		beam.blocker = CratePuzzle.create_blocker(plan.quest_cells["%s@blocker" % id], plan.quest_areas[id], BeamPuzzle.path_cells(beam.lamp, parts, beam.eye))
	if tracker.log.is_done(id):
		beam.finish()
	if beam.blocker:
		world.add_child(PushCrate.new().setup_crate(st, 0, beam.blocker, map))
	world.add_child(BeamPart.new().setup_part(st, BeamPart.LAMP, beam, map))
	world.add_child(BeamPart.new().setup_part(st, BeamPart.EYE, beam, map))
	for i in parts.size():
		world.add_child(BeamPart.new().setup_part(st, i, beam, map))


static func prop_key(cell: Vector2i) -> String:
	return "%d,%d" % [cell.x, cell.y]


## The painted sprite for a plan prop: the biome's skin for its kind, turned round ("<skin>_back")
## when the prop faces away from the camera (-y: a desk on the far side of a cubicle spine) and
## such a sprite exists. Empty for code-drawn props.
static func prop_skin(biome: BiomeDefinition, prop: Dictionary) -> StringName:
	var skin := StringName(biome.prop_skins.get(prop.kind, &""))
	if skin != &"" and (prop.get("facing", Vector2i.ZERO) as Vector2i).y < 0:
		var back := StringName("%s_back" % skin)
		if SpriteMeta.PROPS.has(back):
			return back
	return skin
