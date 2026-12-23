extends TestCase
## Set dressing: rooms look like what their names say, no two sets share a room, and furniture never cuts a
## floor up or stands on something the player needs.

const SEEDS := 10


func _biomes() -> Array[BiomeDefinition]:
	var out: Array[BiomeDefinition] = []
	for file in DirAccess.get_files_at("res://data/biomes"):
		if file.ends_with(".tres"):
			out.append(load("res://data/biomes/%s" % file) as BiomeDefinition)
	return out


func test_every_set_has_themes_and_dressed_rooms() -> void:
	for b in _biomes():
		assert_true(b.themes.size() >= 2, "%s: at least two themes for its plain rooms" % b.id)
		var dressed := 0
		for p in b.prefabs:
			dressed += 0 if p.dressing.is_empty() else 1
		assert_true(dressed >= 4, "%s: %d dressed rooms" % [b.id, dressed])


func test_no_two_sets_share_a_room() -> void:
	var seen := {}
	for b in _biomes():
		for p in b.prefabs:
			var look := "%s%s" % ["/".join(p.rows), p.dressing]
			assert_false(seen.has(look), "%s: %s is the same room as %s" % [b.id, p.id, seen.get(look, "")])
			seen[look] = "%s: %s" % [b.id, p.id]


func test_dressing_keeps_clear_and_floors_dont_repeat_rooms() -> void:
	for b in _biomes():
		var gen := FloorGenerator.new(b)
		var pieces := 0
		for s in SEEDS:
			var where := "%s seed %d" % [b.id, s]
			var plan := gen.generate(2 + s % 3, 900 + s)
			assert_eq(plan.validate(), PackedStringArray(), where)
			var needed := {plan.start_cell: "start", plan.stairs_cell: "exit", plan.story_cell: "story prop", plan.npc_cell: "npc"}
			for id: String in plan.quest_cells:
				needed[plan.quest_cells[id]] = "quest step %s" % id
			for h: Dictionary in plan.hazards:
				var step := ((h.b as Vector2i) - (h.a as Vector2i)).sign()
				var c: Vector2i = h.a
				while c != h.b + step:
					needed[c] = "hazard track"
					c += step
			for p: Dictionary in plan.props:
				if p.kind != &"dressing":
					continue
				pieces += 1
				assert_true(SpriteMeta.PROPS.has(p.skin), "%s: %s has a sprite" % [where, p.skin])
				assert_false(needed.has(p.cell), "%s: %s stands on the %s" % [where, p.skin, needed.get(p.cell, "")])
			var uses := {}
			for room: Dictionary in plan.rooms:
				if room.role == "combat" and room.prefab != &"procedural":
					uses[room.prefab] = int(uses.get(room.prefab, 0)) + 1
					assert_true(uses[room.prefab] <= FloorGenerator.PREFAB_USES_MAX, "%s: %s again" % [where, room.prefab])
		assert_true(pieces >= SEEDS * 20, "%s: %d pieces over %d floors" % [b.id, pieces, SEEDS])


func test_same_seed_dresses_the_same() -> void:
	var b := load("res://data/biomes/hollowmere_manor.tres") as BiomeDefinition
	assert_eq(FloorGenerator.new(b).generate(2, 77).fingerprint(), FloorGenerator.new(b).generate(2, 77).fingerprint())


func test_validators_reject_bad_dressing() -> void:
	var room := RoomPrefab.new()
	room.id = &"t"
	room.tags = ["combat"]
	room.rows = ["....", ".1..", "....", "...."]
	assert_true("\n".join(room.validate()).contains("no entry in dressing"), "a mark needs a piece")
	room.dressing = {"1": "no_such_sprite"}
	assert_true("\n".join(room.validate()).contains("not a SpriteMeta.PROPS sprite"), "a piece needs a sprite")
	room.dressing = {"1": "m_table", "2": "m_table"}
	assert_true("\n".join(room.validate()).contains("isn't in the rows"), "unused marks are mistakes")


func test_showroom_arrows_and_paths_follow_the_walk() -> void:
	var b := load("res://data/biomes/showroom.tres") as BiomeDefinition
	var plan := FloorGenerator.new(b).generate(2, 7)
	var walk := FloorDecor.route(plan, plan.stairs_cell)
	assert_true(walk.size() > 10, "there is a walk to the exit")
	assert_eq(walk[0], plan.start_cell)
	assert_eq(walk[walk.size() - 1], plan.stairs_cell)
	var lay := plan.layout()
	for c in walk:
		assert_true(lay.is_walkable(c), "%s is floor" % c)


func test_campaign_places_look_like_their_stories() -> void:
	for want: Array in [["camp", "t_tent"], ["camp", "t_fire"], ["vat_room", "l_vat"], ["vask_lab", "l_vat"], ["vask_lab", "l_turbine"]]:
		var plan := (load("res://data/campaign/%s.tres" % want[0]) as CampaignMap).to_plan()
		assert_true(plan.props.any(func(p: Dictionary) -> bool: return p.get("skin", &"") == StringName(want[1])), "%s has a %s" % want)
	assert_true((load("res://data/campaign/vask_lab.tres") as CampaignMap).river_water, "Vask's turbines stand on the River Marrow")


## Share of the floor (outside the boss arena) lying in an empty square of FloorGenerator.SCENE_SQUARE cells a side.
func _bare_share(plan: FloorPlan) -> float:
	var lay := plan.layout()
	var taken := {}
	for p: Dictionary in plan.props:
		taken[p.cell] = true
	var side := FloorGenerator.SCENE_SQUARE
	var bare := {}
	var squares := {}
	var total := 0
	for y in range(1, plan.height):
		for x in range(1, plan.width):
			var c := Vector2i(x, y)
			if not lay.is_walkable(c) or plan.boss_arena.has_point(c):
				continue
			total += 1
			if taken.has(c):
				continue
			squares[c] = 1 + mini(int(squares.get(c + Vector2i.LEFT, 0)), mini(int(squares.get(c + Vector2i.UP, 0)), int(squares.get(c - Vector2i.ONE, 0))))
			if squares[c] >= side:
				for dy in side:
					for dx in side:
						bare[c - Vector2i(dx, dy)] = true
	return bare.size() / float(maxi(1, total))


func test_open_sets_have_no_wide_bare_ground() -> void:
	for b in _biomes():
		if b.scenes.is_empty():
			continue
		var gen := FloorGenerator.new(b)
		var share := 0.0
		for s in 6:
			share += _bare_share(gen.generate(2 + s % 3, 400 + s)) / 6.0
		assert_true(share <= 0.22, "%s: %d%% of the floor is empty squares" % [b.id, roundi(share * 100.0)])


func test_boss_arenas_are_furnished_along_the_walls_only() -> void:
	for b in _biomes():
		var gen := FloorGenerator.new(b)
		gen.boss_floor = true
		for s in 2:
			var where := "%s seed %d" % [b.id, 300 + s]
			var plan := gen.generate(5, 300 + s)
			if plan.boss_arena.size == Vector2i.ZERO:
				assert_true(false, "%s: no arena" % where)
				continue
			var pieces := 0
			for p: Dictionary in plan.props:
				if p.kind == &"dressing" and plan.boss_arena.has_point(p.cell):
					pieces += 1
					assert_true(Vector2(p.cell - plan.boss_arena.get_center()).length() >= FloorGenerator.ARENA_CLEAR, "%s: %s is in the middle of the fight" % [where, p.skin])
			assert_true(pieces >= 4, "%s: %d pieces in the arena" % [where, pieces])


func test_validators_reject_bad_scenes() -> void:
	var b := (load("res://data/biomes/grounds.tres") as BiomeDefinition).duplicate() as BiomeDefinition
	assert_eq(b.validate(), PackedStringArray())
	b.arena = [] as Array[StringName]
	assert_true("\n".join(b.validate()).contains("arena"), "every set furnishes its boss arena")
	b = (load("res://data/biomes/grounds.tres") as BiomeDefinition).duplicate() as BiomeDefinition
	b.scenes = [{"id": "t", "rows": ["1."], "dressing": {"1": "no_such_sprite"}}] as Array[Dictionary]
	assert_false(b.validate().is_empty(), "a scene's pieces need sprites")
