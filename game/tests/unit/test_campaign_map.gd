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
				var set_def := m.own_set()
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
	m.hazard_look = "skip"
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
	var m := CampaignState.map(CampaignState.HUB)
	var plan := m.to_plan()
	assert_eq(plan.pods.size(), 1, "the camp has its Pod")
	var pod: Vector2i = plan.pods[0]
	var woke := m.to_plan(0, pod)
	assert_true(woke.start_cell.distance_to(pod) <= 3.0, "waking at a Pod starts beside it (%s vs %s)" % [woke.start_cell, pod])
	assert_eq(woke.layout().spawn_cells.size(), 1, "still one spawn")
	assert_eq(woke.validate(), PackedStringArray())
	assert_eq(m.to_plan(0, pod + Vector2i(1, 0)).start_cell, plan.start_cell, "an old save's Pod that isn't there any more: the map's own start")


func test_only_hubs_have_pods() -> void:
	for id in CampaignState.story_order():
		var m := CampaignState.map(id)
		assert_eq(m.to_plan().pods.size(), 1 if CampaignState.is_hub(id) else 0, "%s: Pods are for coming home to" % id)
	var stray := _map().duplicate() as CampaignMap
	var rows := stray.source_rows()
	var at := rows[_map().to_plan().start_cell.y].find("S")
	rows[_map().to_plan().start_cell.y][at + 1] = "*"
	var path := "user://test_campaign_pod.txt"
	_write(path, rows)
	stray.rows_file = path
	assert_true("\n".join(stray.validate()).contains("are for hubs"), "a Pod in a level is refused")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_gates_have_room_and_their_own_look() -> void:
	for hub_id in CampaignState.HUBS:
		var hub := CampaignState.map(hub_id)
		var cells := hub.gate_cells()
		for i in cells.size():
			for j in i:
				var apart := cells[i] - cells[j]
				assert_true(maxi(absi(apart.x), absi(apart.y)) >= 6, "%s: gates %s and %s don't overlap" % [hub_id, hub.gates[i], hub.gates[j]])
		assert_eq(hub.to_plan().gates, cells)
	var looks := {}
	for g in CampaignState.hub_gates():
		var look := CampaignState.map(g).gate_look()
		assert_true(CampaignMap.GATE_STYLES.has(look), "%s: a gate somebody painted (%s)" % [g, look])
		assert_false(looks.has(look), "no two of the camp's gates look alike (%s)" % look)
		looks[look] = true
	# art/gate_art.py: a column a style; open, shut and both mirrored.
	var sheet := load("res://assets/sprites/gates.png") as Texture2D
	assert_eq(Vector2i(sheet.get_size()), Vector2i(96 * CampaignMap.GATE_STYLES.size(), 144 * 4))


## Matt, 2027-01-01: gates "float in the middle of nowhere". Every way in or out stands in a straight stretch of wall,
## as long as the gate and the walls it brings along (GateWings.RUN cells each way; a doorway indoors takes two), with
## the floor clear in front of it.
func test_gates_and_exits_stand_in_a_wall() -> void:
	for id in CampaignState.story_order():
		var m := CampaignState.map(id)
		var plan := m.to_plan()
		var lay := plan.layout()
		var outdoors := (load("res://data/biomes/%s.tres" % m.biome) as BiomeDefinition).layout_style == "wilds"
		var run := 4 if outdoors else 2
		var ways: Array[Vector2i] = [plan.stairs_cell]
		if CampaignState.is_hub(id):
			ways = plan.gates
		ways.append_array(m.side_cells())
		# The winch gate hangs in the wall itself; the way out is the ground before it.
		for key: String in plan.quest_cells:
			if key.ends_with("@gate"):
				ways[0] = plan.quest_cells[key]
		for at in ways:
			var stands := false
			for back: Vector2i in [Vector2i(0, -1), Vector2i(-1, 0)]:
				var along := Vector2i(back.y, back.x)
				var whole := true
				for i in range(-run, run + 1):
					whole = whole and lay.is_wall(at + back + along * i)
				for i in range(-1, 2):
					whole = whole and lay.is_walkable(at - back + along * i)
				stands = stands or whole
			assert_true(stands, "%s: the gate at %s stands in a wall" % [id, at])


## Every set has its own doorways and boss gates, every outdoor one its own gate walls (art/gatehouse_art.py).
func test_every_set_has_its_own_gates() -> void:
	var wings := FileAccess.get_file_as_string("res://entities/props/gate_wings.gd")
	var sets := wings.substr(wings.find("const SETS")).get_slice("]\n", 0)
	var kinds := wings.substr(wings.find("const KINDS")).get_slice("]\n", 0)
	var count := 0
	for file in ResourceLoader.list_directory("res://data/biomes"):
		if not file.ends_with(".tres"):
			continue
		count += 1
		var biome := load("res://data/biomes/" + file) as BiomeDefinition
		assert_true(sets.contains('&"%s"' % biome.id), "%s has doorways and boss gates of its own" % biome.id)
		if biome.layout_style == "wilds":
			assert_true(kinds.contains('&"%s"' % biome.id), "%s has gate walls of its own" % biome.id)
	# A column a set (and the grille), five ways out or gate widths, and the same again mirrored.
	assert_eq(Vector2i((load("res://assets/sprites/exits.png") as Texture2D).get_size()), Vector2i(72 * (count + 1), 104 * 10))
	assert_eq(Vector2i((load("res://assets/sprites/boss_gates.png") as Texture2D).get_size()), Vector2i(136 * count, 148 * 10))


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
	assert_true(vat.pods.is_empty(), "with no Pod: the first one is at the camp")


## The Dungeon is silent through Act 1 and finds its voice in Act 2 (Matt, 2026-12-30: like Planet in Alpha Centauri).
## A new line from it belongs to that arc: add it here on purpose (STORY_GUIDE "The System AI in stories").
func test_the_dungeon_only_speaks_where_the_story_has_it_speak() -> void:
	var voice := {"floor_31": 1, "pumping_station": 2, "lowfield": 2, "ashgate": 2, "hall_of_records": 2, "boards_tower": 2}
	for file in ResourceLoader.list_directory("res://data/campaign"):
		if not file.ends_with(".tres"):
			continue
		var id := file.get_basename()
		var m := load("res://data/campaign/%s" % file) as CampaignMap
		var said := str([m.intro, m.steps, m.npc, m.folk, m.outros, m.recordings]).count("The System AI")
		assert_eq(said, int(voice.get(id, 0)), "%s: lines from the System AI" % id)
	assert_false(FileAccess.get_file_as_string("res://data/campaign/quests.json").contains("The System AI"), "tickets are between people")


func test_a_map_intro_plays_once_per_campaign() -> void:
	var c := CampaignState.new()
	assert_true(c.first_visit(&"camp"))
	assert_false(c.first_visit(&"camp"), "only the first time")
	assert_true(c.first_visit(&"service_shaft"))


func test_every_gate_map_returns_to_its_hub_and_can_be_opened() -> void:
	for hub_id in CampaignState.HUBS:
		var hub := CampaignState.map(hub_id)
		assert_eq(hub.gate_cells().size(), hub.gates.size(), "%s: one G per gate" % hub_id)
		assert_eq(hub.to_plan().stairs_cell, hub.gate_cells()[0], "the first gate stands in for the exit")
		assert_eq(hub.validate(), PackedStringArray())
		for g in hub.gates:
			var m := CampaignState.map(g)
			assert_true(m != null, "%s exists" % g)
			if m == null or CampaignState.is_hub(g):
				continue
			if m.next_map != hub_id:
				# Or straight on: the door in the Hollow Hill is the lab's own back stairs.
				assert_true(m.unlocks.has(m.next_map) and hub.gates.has(m.next_map), "%s's exit leads home, or on to the place it opens" % m.id)
			assert_eq(m.validate(), PackedStringArray())
	# Every gate can be opened: clear the maps in the order the story meets them.
	var c := CampaignState.create(7, GameContent.org(&"gravemark"))
	assert_eq(c.open_gates, ["test_grounds"] as Array[String], "one gate starts open")
	for id in CampaignState.story_order():
		for hub_id in CampaignState.HUBS:
			if id != CampaignState.HUB and CampaignState.hub_gates(hub_id).has(id):
				assert_true(c.is_gate_open(id), "%s is open by the time the story gets there" % id)
		c.first_visit(id)
		c.travel(id)
		c.clear_map(id)


func test_the_acts_run_in_order() -> void:
	var route: Array[StringName] = [&"test_grounds"]
	while not CampaignState.map(route[-1]).unlocks.is_empty():
		route.append(CampaignState.map(route[-1]).unlocks[0])
	assert_eq(route, [&"test_grounds", &"wychwood_edge", &"deep_wychwood", &"hollow_hill", &"vask_lab", &"lowfield"] as Array[StringName])
	assert_eq(CampaignState.story_order().slice(-10), [&"lowfield", &"thresh_farm", &"mill_hill", &"floor_31", &"pumping_station",
		&"ashgate", &"canal_quays", &"market_ward", &"hall_of_records", &"boards_tower"] as Array[StringName])
	var heart := CampaignState.map(&"deep_wychwood").to_plan()
	assert_false(heart.boss.is_empty(), "Warden Ashby waits in the Heart of Wychwood")
	var lab := CampaignState.map(&"vask_lab")
	assert_eq(str(lab.npc.get("giver", "")), "vask", "Vask is in her lab and hands out a ticket")


func test_a_map_can_have_its_own_boss_and_light() -> void:
	var station := CampaignState.map(&"pumping_station")
	var sewers := load("res://data/biomes/sewers.tres") as BiomeDefinition
	var here := station.set_for(sewers)
	assert_eq(here.boss.id, &"mr_penstock", "Penstock, not the Sewers' own boss")
	assert_true(sewers.boss.id != &"mr_penstock", "and only here: the set itself is untouched")
	assert_eq(CampaignState.map(&"wychwood_edge").set_for(sewers), sewers, "a map with nothing to change uses the set as it is")
	var fields := load("res://data/biomes/lowfield.tres") as BiomeDefinition
	assert_eq(fields.darkness_for(null), 0.0, "daylight up top")
	assert_true(CampaignState.map(&"floor_31").set_for(fields).darkness_for(null) > 0.3, "none on Floor 31")


func test_lowfield_has_houses_people_and_a_windmill() -> void:
	var village := CampaignState.map(&"lowfield")
	var plan := village.to_plan()
	assert_eq(plan.enemy_count(), 0, "nothing hunts you in the village")
	assert_true(plan.buildings.size() >= 4)
	for b: Dictionary in plan.buildings:
		assert_true((b.door as Array).is_empty() or not (b.walls as Array).is_empty())
	assert_eq(village.cells_of("f").size(), village.folk.size())
	var hill := CampaignState.map(&"mill_hill")
	var at := hill.cells_of("o")[0]
	assert_false(hill.to_plan().layout().is_walkable(at), "nobody walks through the mill")


## Pip waits in Lamp Square until the Market Ward is empty; then the same square has the two of them in it.
func test_people_in_ashgate_come_and_go_with_the_story() -> void:
	var quarter := CampaignState.map(&"ashgate")
	assert_eq(quarter.to_plan().enemy_count(), 0, "nothing hunts you in the Old Quarter")
	assert_eq(quarter.cells_of("f").size(), quarter.folk.size())
	for at in quarter.cells_of("f"):
		assert_true(quarter.to_plan().layout().is_walkable(at), "there is floor under %s" % at)
	var c := CampaignState.create(7, GameContent.org(&"gravemark"))
	var about := func() -> Array[String]:
		var out: Array[String] = []
		for who: Dictionary in quarter.folk:
			if c.is_about(who):
				out.append(str(who.label))
		return out
	assert_eq(about.call(), ["Mrs Abara, baker", "Pip"] as Array[String])
	c.clear_map(&"canal_quays")
	assert_true((about.call() as Array).has("Nell Cray, county drains"), "Nell came up on the first barge")
	c.clear_map(&"market_ward")
	assert_true((about.call() as Array).has("Tomas, Pip's dad"), "he came back for her")
	assert_eq((about.call() as Array).count("Pip"), 1, "and Pip isn't in two places")
	c.clear_map(&"boards_tower")
	assert_false((about.call() as Array).has("Nell Cray, county drains"), "nor is Nell")


## A city is houses, not wall tiles: every city map is built up, on solid ground, and clear of its ways in and out.
func test_city_maps_are_built_of_terraces() -> void:
	var sheet := (load("res://assets/tiles/terraces.png") as Texture2D).get_size()
	assert_eq(sheet, Vector2(480, 80), "ten fronts of 48x40, lit and dark")
	for id: StringName in [&"ashgate", &"canal_quays", &"market_ward"]:
		var city := CampaignState.map(id)
		var layout := city.to_plan().layout()
		assert_true(city.terraces.size() >= 20, "%s has streets of houses" % id)
		for i in city.terraces.size():
			var block := city.terraces[i]
			for j in range(i + 1, city.terraces.size()):
				assert_false(block.intersects(city.terraces[j]), "%s: two houses in one place at %s" % [id, block])
			for y in range(block.position.y, block.end.y):
				for x in range(block.position.x, block.end.x):
					assert_false(layout.is_walkable(Vector2i(x, y)), "%s: a house over the street at %d,%d" % [id, x, y])
	var square := CampaignState.map(&"ashgate")
	assert_eq(square.landmark, &"clock_tower")
	assert_false(square.to_plan().layout().is_walkable(square.cells_of("o")[0]), "nobody walks through the clock tower")


## Matt, 2026-12-31: "Lamp posts should make sense in their arrangement". A street lamp stands beside a street, a quay or
## a square's edge, never in the way and never crowding the next one.
func test_street_lamps_stand_in_order() -> void:
	for id: StringName in [&"ashgate", &"canal_quays", &"market_ward"]:
		var city := CampaignState.map(id)
		var ground := city.ground_rows()
		var lamps: Array[Vector2i] = []
		for ch: String in city.dressing:
			if str(city.dressing[ch]) in ["v_lamp", "v_lamp_off"]:
				lamps.append_array(city.cells_of(ch))
		assert_true(lamps.size() >= 24, "%s is lit from end to end (%d)" % [id, lamps.size()])
		for i in lamps.size():
			var at := lamps[i]
			assert_true(ground[at.y][at.x] != "o" or id == &"market_ward", "%s: a lamp in the road at %s" % [id, at])
			var kerb := false
			var paved := ground[at.y][at.x] == "f"
			for y in range(at.y - 2, at.y + 3):
				for x in range(at.x - 2, at.x + 3):
					kerb = kerb or ground[y][x] == "o"
			assert_true(kerb or paved, "%s: the lamp at %s lights nobody's way" % [id, at])
			for j in range(i + 1, lamps.size()):
				assert_true(Vector2(at - lamps[j]).length() >= 4.0, "%s: lamps on top of each other at %s and %s" % [id, at, lamps[j]])


func test_a_dark_lamp_waits_for_a_real_step() -> void:
	var quays := CampaignState.map(&"canal_quays").duplicate() as CampaignMap
	assert_true(quays.unlit_lamps.size() >= 5)
	assert_eq(quays.validate().size(), 0)
	quays.unlit_lamps = [{"cell": quays.unlit_lamps[0].cell, "after": "nobody"}] as Array[Dictionary]
	assert_true(quays.validate().size() > 0)


func test_a_terrace_on_the_street_is_refused() -> void:
	var city := CampaignState.map(&"ashgate").duplicate() as CampaignMap
	assert_eq(city.validate().size(), 0)
	var at := city.cells_of("f")[0]
	city.terraces = [Rect2i(at - Vector2i(1, 1), Vector2i(4, 4))] as Array[Rect2i]
	assert_true(city.validate().size() > 0, "it stands on somebody")


func test_a_person_needs_something_to_say() -> void:
	var m := CampaignState.map(&"lowfield").duplicate() as CampaignMap
	m.folk = m.folk.duplicate(true)
	m.folk[0].erase("lines")
	assert_true(" ".join(m.validate()).contains("needs a label and lines"))


func test_the_pumping_station_runs_on_the_river() -> void:
	var plan := (load("res://data/campaign/pumping_station.tres") as CampaignMap).to_plan()
	assert_true(plan.rivers.size() >= 4, "the river and a race for each wheel (%d)" % plan.rivers.size())
	var flows := {}
	for r: Dictionary in plan.rivers:
		flows[(r.flow as Vector2i).abs()] = true
	assert_eq(flows.size(), 2, "the races run off across the river's way")
	var lay := plan.layout()
	for b: Dictionary in plan.bridges:
		for c: Vector2i in b.cells:
			assert_false(lay.is_pit(c + b.across) and lay.is_pit(c - b.across), "the planks at %s lead somewhere" % c)


func test_a_map_can_have_its_own_tiles() -> void:
	var m := load("res://data/campaign/floor_31.tres") as CampaignMap
	assert_eq(m.set_for(load("res://data/biomes/%s.tres" % m.biome)).tile_art, &"floor_31")
	var copy := m.duplicate() as CampaignMap
	copy.tile_art = &"no_such_sheet"
	assert_true("\n".join(copy.validate()).contains("tile_art"), "a map's tiles have to exist")


## Matt's playtest (2026-12-28): the levels were tiny. Ten to fifteen minutes each: room to walk, and things to do.
func test_levels_are_big_and_have_a_quest_in_stages() -> void:
	for id: StringName in [&"test_grounds", &"wychwood_edge", &"deep_wychwood", &"hollow_hill", &"vask_lab", &"thresh_farm", &"mill_hill", &"floor_31", &"pumping_station",
		&"canal_quays", &"market_ward", &"hall_of_records", &"boards_tower"]:
		var m := CampaignState.map(id)
		var plan := m.to_plan()
		assert_true(plan.width * plan.height >= 13000, "%s is %dx%d" % [id, plan.width, plan.height])
		assert_true(plan.enemy_count() >= 60, "%s has %d enemies" % [id, plan.enemy_count()])
		var log := QuestLog.from_steps(m.steps)
		assert_true(log.stages().size() >= 3, "%s: its quest has stages (%d)" % [id, log.stages().size()])
		assert_true(m.places.size() >= 4, "%s: its places have names" % id)
		assert_false(m.goal.is_empty(), "%s: says what you're here for" % id)


## A level's boss is the last thing its quest asks for, and its gates know it.
func test_level_bosses_wait_for_the_quest() -> void:
	for id in CampaignState.story_order():
		var m := CampaignState.map(id)
		var plan := m.to_plan()
		if plan.boss.is_empty():
			continue
		assert_true(m.arena.has_point(plan.boss.cell), "%s: the boss is in its arena" % id)
		var log := QuestLog.from_steps(m.steps)
		var fight := ""
		for s: Dictionary in m.steps:
			if str(s.kind) == "boss":
				fight = str(s.id)
		assert_true(fight != "", "%s: the fight is a step" % id)
		assert_false(log.ready_for_boss(), "%s: shut on arrival" % id)
		for s: Dictionary in m.steps:
			if str(s.id) == fight:
				break
			log.complete(str(s.id))
		assert_true(log.ready_for_boss(), "%s: open once the rest is done" % id)
		assert_false(log.main_done(), "%s: and the exit waits for the fight" % id)


## The painted sheets have a column for every kind of tree and ground the maps can name.
func test_tree_and_ground_sheets_match_their_lists() -> void:
	assert_eq((load("res://assets/sprites/trees.png") as Texture2D).get_width(), 72 * CampaignMap.TREE_KINDS.size())
	assert_eq((load("res://assets/tiles/ground_cover.png") as Texture2D).get_width(), 32 * CampaignMap.GROUND.size())


## Matt's playtest (2026-12-30): named regions "should show somehow on the map", "each region should be larger, and show
## why you are transiting from one region to another". Outdoors every step belongs to one, none is a pocket, and whichever
## way you leave there's something to cross and a word for it.
func test_outdoor_levels_are_divided_into_large_regions() -> void:
	for id: StringName in [&"test_grounds", &"wychwood_edge", &"deep_wychwood", &"hollow_hill", &"thresh_farm", &"mill_hill", &"floor_31", &"canal_quays", &"market_ward"]:
		var m := CampaignState.map(id)
		assert_true(m.places_file != "", "%s is divided up" % id)
		assert_true(m.places.size() >= 4 and m.places.size() <= 6, "%s has %d regions" % [id, m.places.size()])
		var plan := m.to_plan()
		var lay := plan.layout()
		var sizes := {}
		var lost := 0
		var unsaid := {}
		for y in plan.height:
			for x in plan.width:
				var cell := Vector2i(x, y)
				if not lay.is_walkable(cell):
					continue
				var here := m.place_at(cell)
				if here < 0:
					lost += 1
					continue
				sizes[here] = int(sizes.get(here, 0)) + 1
				for step: Vector2i in [Vector2i.RIGHT, Vector2i.DOWN]:
					var there := m.place_at(cell + step)
					if lay.is_walkable(cell + step) and there != here and m.crossing(here, there) == "":
						unsaid["%s / %s" % [m.places[here].name, m.places[there].name if there >= 0 else "nowhere"]] = true
		assert_eq(lost, 0, "%s: every step is somewhere" % id)
		assert_true(unsaid.is_empty(), "%s: says what you cross (%s)" % [id, unsaid.keys()])
		for i in m.places.size():
			assert_true(int(sizes.get(i, 0)) >= 1300, "%s: %s is large (%d cells)" % [id, m.places[i].name, int(sizes.get(i, 0))])
			assert_eq(m.place_at(m.place_middle(i)), i, "%s: %s's name sits on it" % [id, m.places[i].name])


func test_rooms_are_places_too() -> void:
	var m := CampaignState.map(&"vask_lab")
	assert_eq(str(m.places[m.place_at(Vector2i(50, 15))].name), "The Open Office")
	assert_eq(m.place_at(Vector2i(-1, 4)), -1, "off the map is nowhere")
	assert_eq(m.crossing(0, 1), "", "a doorway speaks for itself")


## Matt (2026-12-31): "There shouldn't be any portion of a map unused. If it's not needed, make another portion larger or
## cut it out." The way the story takes (start, each quest step in order, exit) has to come near every open cell, and
## every named part of a map has to be on it. `Map.trim` (maps/compose.py) grows wood over what the story doesn't use.
func test_every_part_of_a_map_is_used() -> void:
	const NEAR := 28
	for id in CampaignState.story_order():
		var m := CampaignState.map(id)
		var plan := m.to_plan()
		var stops := _story_stops(m, plan)
		var way := _story_way(plan, stops)
		assert_true(way.has(plan.stairs_cell), "%s: the story leads to the way out" % id)
		# How far every cell is from the way, the larger of across and down, near enough to a screen.
		var far := 0
		var worst := Vector2i.ZERO
		var lay := plan.layout()
		var close := {}
		for c: Vector2i in way:
			close[c / 4] = true
		for y in plan.height:
			for x in plan.width:
				if not lay.is_walkable(Vector2i(x, y)):
					continue
				var near := false
				for b: Vector2i in close:
					if (b * 4 + Vector2i(2, 2)).distance_squared_to(Vector2i(x, y)) <= NEAR * NEAR:
						near = true
						break
				if not near:
					far += 1
					worst = Vector2i(x, y)
		assert_true(far <= 60, "%s: the story never goes near %d cells, such as %s" % [id, far, worst])
		var visited := {}
		for c: Vector2i in (stops if m.places_file != "" else way.keys()):
			visited[m.place_at(c)] = true
		for i in m.places.size():
			assert_true(visited.has(i), "%s: the story needs %s" % [id, m.places[i].name])


## Start, then what the quest sends you to in order (or the recordings and people, on a map without one), then out.
func _story_stops(m: CampaignMap, plan: FloorPlan) -> Array[Vector2i]:
	var stops: Array[Vector2i] = [plan.start_cell]
	if m.steps.is_empty():
		stops.append_array(m.recording_cells())
		if plan.npc_cell.x >= 0:
			stops.append(plan.npc_cell)
		stops.append_array(m.cells_of("f"))
	for s: Dictionary in m.steps:
		for key in QuestLog.cell_keys(s):
			if plan.quest_cells.has(key):
				stops.append(plan.quest_cells[key])
	stops.append_array(plan.gates)
	stops.append(plan.stairs_cell)
	return stops


## Every cell of the shortest walk from each stop to the next.
func _story_way(plan: FloorPlan, stops: Array[Vector2i]) -> Dictionary:
	var lay := plan.layout()
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(0, 0, plan.width, plan.height)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for y in plan.height:
		for x in plan.width:
			grid.set_point_solid(Vector2i(x, y), not lay.is_passable(Vector2i(x, y)))
	for c in stops:  # Townsfolk stand on a cell of their own.
		grid.set_point_solid(c, false)
	var way := {}
	for i in range(1, stops.size()):
		for c in grid.get_id_path(stops[i - 1], stops[i]):
			way[c] = true
	return way


func test_a_level_can_have_its_own_creatures() -> void:
	var base := load("res://data/biomes/kitchens.tres") as BiomeDefinition
	var m := CampaignState.map(&"ice_house").duplicate() as CampaignMap
	assert_eq((m.own_set().enemies[&"grunt"] as EnemyDefinition).id, &"silverfish_swarm")
	assert_eq(m.own_set().enemies[&"hr_rep"], base.enemies[&"hr_rep"], "whoever it doesn't name is the set's")
	assert_true(base.enemies[&"grunt"] != m.own_set().enemies[&"grunt"], "and the set itself isn't touched")
	m.cast = {"grunt": "silverfish_swarm", "spitter": "nobody"}
	assert_true("\n".join(m.validate()).contains("no enemy 'nobody'"))
	m.cast = {"grunt": "crypt_bat", "spitter": "marsh_wisp", "supervisor": "sink_lamprey", "gargoyle": "crypt_bat"}
	assert_true("\n".join(m.validate()).contains("both fight by 'swoop'"), "no two of them fight alike")


func test_a_side_place_goes_back_and_nowhere_else() -> void:
	var m := CampaignState.map(&"ice_house").duplicate() as CampaignMap
	m.next_map = &"camp"
	assert_true("\n".join(m.validate()).contains("leads back to test_grounds"))
	var park := CampaignState.map(&"test_grounds").duplicate() as CampaignMap
	assert_eq(park.side_cells().size(), park.sides.size())
	var door := park.side_cells()[0]
	var plan := park.to_plan(0, door)
	assert_true(plan.start_cell.distance_to(door) < 3.0 and plan.start_cell != door, "you come back out beside the door")
	park.sides = []
	assert_true("\n".join(park.validate()).contains("1 marks '@' for 0 side places"))
