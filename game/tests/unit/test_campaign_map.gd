extends TestCase
## Campaign step C3: a hand-built CampaignMap becomes a FloorPlan the floor builder can use unchanged.

const TEST_MAP := "res://data/campaign/test_grounds.tres"


func _map() -> CampaignMap:
	return load(TEST_MAP)


func test_every_campaign_map_is_valid() -> void:
	var found := 0
	for file in DirAccess.get_files_at("res://data/campaign"):
		if file.ends_with(".tres"):
			var m := load("res://data/campaign/%s" % file) as CampaignMap
			assert_true(m != null, "%s is a CampaignMap" % file)
			if m:
				found += 1
				assert_eq(m.validate(), PackedStringArray(), file)
				assert_false(m.journal.is_empty(), "%s: has a Journal entry" % file)
				assert_false(m.intro.is_empty(), "%s: says where you are on arrival" % file)
				assert_true(CampaignState.story_order().has(m.id), "%s: is on the campaign's road" % file)
				assert_true(ResourceLoader.exists("res://data/biomes/%s.tres" % m.biome), "%s: its set exists" % file)
				var set_def := load("res://data/biomes/%s.tres" % m.biome) as BiomeDefinition
				for pack: Dictionary in m.to_plan().packs:
					for e: Dictionary in pack.enemies:
						assert_true(set_def.enemies.has(e.kind), "%s: its set has a %s" % [file, e.kind])
	assert_true(found >= 1, "found campaign maps")


func test_test_map_is_big_and_fixed() -> void:
	var m := _map()
	var plan := m.to_plan(1)
	assert_true(plan.width * plan.height >= 4 * 64 * 64, "the test map is at least four floors' area (%dx%d)" % [plan.width, plan.height])
	assert_eq(plan.to_ascii(), m.to_plan(99).to_ascii(), "the map never changes with the seed")
	assert_eq(plan.layout().spawn_cells, [plan.start_cell] as Array[Vector2i], "one spawn, at S")
	assert_true(plan.rooms.size() >= 4)


func test_packs_group_and_roll_inside_the_zone_band() -> void:
	var m := _map()
	var plan := m.to_plan()
	assert_true(plan.packs.size() >= 10, "the test map has packs (%d)" % plan.packs.size())
	for pack: Dictionary in plan.packs:
		assert_true(int(pack.level) >= m.level_min and int(pack.level) <= m.level_max, "pack level %d in band" % int(pack.level))
		assert_true(int(pack.room) >= 0, "pack %d sits in a room" % int(pack.id))
		var anchor: Vector2i = pack.anchor
		for e: Dictionary in pack.enemies:
			var c: Vector2i = e.cell
			assert_true(c.distance_to(anchor) <= 12.0, "pack members stay together")


func test_legend_marks_become_plan_fields() -> void:
	var m := CampaignMap.new()
	m.id = &"tiny"
	m.biome = &"grounds"
	var path := "user://test_campaign_tiny.txt"
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("\n".join(PackedStringArray([
		"##########################",
		"#S..\"\"......#...........X#",
		"#....gg.....#.....c......#",
		"#....g......+.....C...B..#",
		"#...........#............#",
		"#.....?.n...#.....t...ss.#",
		"##########################",
	])))
	f.close()
	m.rows_file = path
	var plan := m.to_plan()
	assert_eq(plan.start_cell, Vector2i(1, 1))
	assert_eq(plan.stairs_cell, Vector2i(24, 1))
	assert_eq(plan.cover.size(), 2)
	assert_eq(plan.packs.size(), 2, "the g's are one pack, the s's another")
	assert_eq((plan.packs[0].enemies as Array).size(), 3)
	assert_eq(plan.props.size(), 3)
	assert_eq(plan.boss.cell, Vector2i(22, 3))
	assert_eq(plan.story_cell, Vector2i(6, 5))
	assert_eq(plan.npc_cell, Vector2i(8, 5))
	assert_true(plan.layout().is_door(Vector2i(12, 3)), "doors pass through")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_recordings_tracks_and_bridges() -> void:
	var m := CampaignMap.new()
	m.id = &"tiny_river"
	m.biome = &"sewers"
	m.hazard_look = "barrel"
	m.river_flow = Vector2i(1, 0)
	m.recordings = [{"label": "Tape", "lines": [{"speaker": "Dr. Vask", "text": "Testing."}]}]
	var path := "user://test_campaign_river.txt"
	var good := PackedStringArray([
		"##########################",
		"#S....1.....#...........X#",
		"#...........#............#",
		"#....<....>.+............#",
		"#...........#............#",
		"####==################==##",
		"#~~~==~~~~~~~~~~~~~~~~==~#",
		"####==################==##",
		"#..........d......<......#",
		"#.......r................#",
		"#.................>......#",
		"#........................#",
		"#........................#",
		"##########################",
	])
	_write(path, good)
	m.rows_file = path
	assert_eq(m.validate(), PackedStringArray())
	var plan := m.to_plan()
	assert_eq(m.recording_cells(), [Vector2i(6, 1)] as Array[Vector2i])
	assert_eq(plan.hazards.size(), 2)
	assert_eq([plan.hazards[0].a, plan.hazards[0].b], [Vector2i(5, 3), Vector2i(10, 3)])
	assert_eq([plan.hazards[1].a, plan.hazards[1].b], [Vector2i(18, 8), Vector2i(18, 10)], "a track can run down a column")
	assert_eq(plan.bridges.size(), 2, "each patch of = is a bridge")
	assert_eq(plan.bridges[0].across, Vector2i(0, 1), "walked across the flow")
	assert_eq((plan.rivers[0].cells as Array).size(), 20, "the ~ cells are the river")
	good[3] = "#....<....c>+............#"
	_write(path, good)
	assert_false(m.validate().is_empty(), "a crate on a track is caught")
	good[3] = "#....<......+............#"
	_write(path, good)
	assert_false(m.validate().is_empty(), "so is a track with no end")
	good[3] = "#...........+..........2.#"
	_write(path, good)
	assert_false(m.validate().is_empty(), "and a mark with no recording")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _write(path: String, rows: PackedStringArray) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("\n".join(rows))
	f.close()


func test_pods_are_checkpoints_and_move_the_start() -> void:
	var m := _map()
	var plan := m.to_plan()
	assert_true(plan.pods.size() >= 2, "the test map has Pods")
	var pod: Vector2i = plan.pods[1]
	var woke := m.to_plan(0, pod)
	assert_true(woke.start_cell.distance_to(pod) <= 3.0, "waking at a Pod starts beside it (%s vs %s)" % [woke.start_cell, pod])
	assert_eq(woke.layout().spawn_cells.size(), 1, "still one spawn")
	assert_eq(woke.validate(), PackedStringArray())


func test_the_prologue_leads_from_the_vat_to_the_camp() -> void:
	assert_eq(CampaignState.FIRST_MAP, &"vat_room")
	var route: Array[StringName] = []
	var at := CampaignState.FIRST_MAP
	for i in 5:
		var m := load("res://data/campaign/%s.tres" % at) as CampaignMap
		assert_true(m != null, "%s exists" % at)
		if m == null:
			return
		assert_eq(m.validate(), PackedStringArray())
		assert_false(m.intro.is_empty(), "%s says where you are on arrival" % at)
		route.append(at)
		at = m.next_map
	assert_eq(route, [&"vat_room", &"old_lab", &"service_shaft", &"overflow_drain", &"camp"] as Array[StringName])
	var vat := (load("res://data/campaign/vat_room.tres") as CampaignMap).to_plan()
	assert_eq(vat.enemy_count(), 0, "you wake somewhere quiet")
	assert_true(vat.pods.size() >= 1, "the Vat is a Pod")


func test_a_map_intro_plays_once_per_campaign() -> void:
	var c := CampaignState.new()
	assert_true(c.first_visit(&"camp"))
	assert_false(c.first_visit(&"camp"), "only the first time")
	assert_true(c.first_visit(&"service_shaft"))


func test_every_gate_map_returns_to_the_camp_and_can_be_opened() -> void:
	var hub := CampaignState.map(CampaignState.HUB)
	assert_eq(hub.gate_cells().size(), hub.gates.size(), "one G per gate")
	assert_eq(hub.to_plan().stairs_cell, hub.gate_cells()[0], "the first gate stands in for the exit")
	for g in hub.gates:
		var m := CampaignState.map(g)
		assert_true(m != null, "%s exists" % g)
		if m == null:
			continue
		assert_eq(m.next_map, CampaignState.HUB, "%s's exit leads home" % m.id)
		assert_eq(m.validate(), PackedStringArray())
	# Every gate can be opened: walk the unlocks from the gates that start open.
	var open: Array[StringName] = []
	for g in hub.gates:
		if CampaignState.opener_of(g) == &"":
			open.append(g)
	assert_eq(open, [&"test_grounds"] as Array[StringName], "one gate starts open")
	var i := 0
	while i < open.size():
		for g in CampaignState.map(open[i]).unlocks:
			if not open.has(g):
				open.append(g)
		i += 1
	assert_eq(open.size(), hub.gates.size(), "clearing maps opens every gate")


func test_act_one_runs_grounds_edge_heart_lab() -> void:
	var route: Array[StringName] = [&"test_grounds"]
	while not CampaignState.map(route[-1]).unlocks.is_empty():
		route.append(CampaignState.map(route[-1]).unlocks[0])
	assert_eq(route, [&"test_grounds", &"wychwood_edge", &"deep_wychwood", &"vask_lab"] as Array[StringName])
	var heart := CampaignState.map(&"deep_wychwood").to_plan()
	assert_false(heart.boss.is_empty(), "Warden Ashby waits in the Heart of Wychwood")
	assert_true(heart.pods.size() >= 1, "with a Pod on the way")
	var lab := CampaignState.map(&"vask_lab")
	assert_eq(str(lab.npc.get("giver", "")), "vask", "Vask is in her lab and hands out a ticket")
