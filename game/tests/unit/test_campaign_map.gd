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
				assert_true(ResourceLoader.exists("res://data/biomes/%s.tres" % m.biome), "%s: its set exists" % file)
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
	for i in 3:
		var m := load("res://data/campaign/%s.tres" % at) as CampaignMap
		assert_true(m != null, "%s exists" % at)
		if m == null:
			return
		assert_eq(m.validate(), PackedStringArray())
		assert_false(m.intro.is_empty(), "%s says where you are on arrival" % at)
		route.append(at)
		at = m.next_map
	assert_eq(route, [&"vat_room", &"service_shaft", &"camp"] as Array[StringName])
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
	for i in hub.gates.size():
		var m := CampaignState.map(hub.gates[i])
		assert_true(m != null, "%s exists" % hub.gates[i])
		if m == null:
			continue
		assert_eq(m.next_map, CampaignState.HUB, "%s's exit leads home" % m.id)
		if i > 0:
			assert_true(CampaignState.opener_of(m.id) != &"", "some map opens %s" % m.id)
