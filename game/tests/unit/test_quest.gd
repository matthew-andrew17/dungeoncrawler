extends TestCase
## Quest steps (docs/QUEST_PLAN.md): QuestLog rules, the story validator and where the generator puts them.

const STEPS := [
	{"id": "talk", "kind": "talk", "label": "Ask"},
	{"id": "key", "kind": "find", "label": "Find the key", "item": "Key", "icon": "study_key", "requires": ["talk"]},
	{"id": "door", "kind": "use", "label": "Unlock", "requires": ["key"], "lock": true, "at": "vault"},
	{"id": "read", "kind": "read", "label": "Read", "requires": ["door"], "at": "vault"},
	{"id": "tin", "kind": "find", "label": "Side", "item": "Tin", "icon": "wages_tin", "main": false},
]


func test_steps_open_in_order_and_main_steps_open_the_exit() -> void:
	var log := QuestLog.from_steps(STEPS)
	assert_true(log.is_available("talk") and log.is_available("tin"))
	assert_false(log.is_available("key"), "the key waits on the talk")
	assert_false(log.complete("door"), "can't use the lock without the key")
	assert_eq(str(log.next_main().id), "talk")
	for id: String in ["talk", "key", "door"]:
		assert_true(log.complete(id), id)
	assert_false(log.main_done(), "the read step is still main")
	assert_true(log.complete("read"))
	assert_true(log.main_done(), "side steps don't hold the exit")
	assert_true(log.next_main().is_empty())
	assert_eq(log.done_ids(), ["talk", "key", "door", "read"] as Array[String])
	var resumed := QuestLog.from_steps(STEPS, ["talk", "key"])
	assert_true(resumed.is_available("door"), "a resume keeps done steps")
	assert_eq(str(resumed.rows()[3].state), "locked")


func test_validator_catches_broken_steps() -> void:
	assert_true(QuestLog.validate(STEPS, true, true, "ok").is_empty(), str(QuestLog.validate(STEPS, true, true, "ok")))
	var bad := [
		{"id": "a", "kind": "find", "label": "x"},
		{"id": "b", "kind": "use", "label": "y", "lock": true, "at": "far", "requires": ["zzz"]},
		{"id": "c", "kind": "talk", "label": "z", "main": false},
		{"id": "d", "kind": "read", "label": "w", "requires": ["c"]},
	]
	var errors := " ".join(QuestLog.validate(bad, false, true, "bad"))
	for want: String in ["names its item", "only the vault", "isn't an earlier step", "needs the chapter's npc", "wait on a side step"]:
		assert_true(errors.contains(want), "%s in %s" % [want, errors])


func test_hollowmere_floors_place_every_step_reachably() -> void:
	_check_placement(&"gravemark", [1, 2])


func test_bureau_floors_place_every_step_reachably() -> void:
	_check_placement(&"bureau", [1])


func test_velocorp_floors_place_every_step_reachably() -> void:
	_check_placement(&"velocorp", [2])


func test_a_sequence_puzzle_wants_its_order() -> void:
	var p := QuestPuzzle.from_step({"kind": "sequence", "parts": ["a", "b", "c"]})
	assert_eq(p.next_part(), 0)
	assert_eq(p.press(0), QuestPuzzle.Result.PROGRESS)
	assert_eq(p.press(2), QuestPuzzle.Result.RESET, "out of order resets")
	assert_eq(p.lit.size(), 0)
	assert_eq(p.press(1), QuestPuzzle.Result.RESET, "a wrong first part resets too")
	p.press(0)
	p.press(1)
	assert_eq(p.press(2), QuestPuzzle.Result.SOLVED)
	assert_eq(p.next_part(), -1)
	assert_eq(p.press(0), QuestPuzzle.Result.NOTHING, "solved stays solved")


func test_a_timed_puzzle_runs_against_the_clock() -> void:
	var p := QuestPuzzle.from_step({"kind": "timed", "parts": ["a", "b"], "time": 5.0})
	assert_eq(p.tick(10.0), QuestPuzzle.Result.NOTHING, "the clock starts on the first plate")
	assert_eq(p.press(1), QuestPuzzle.Result.PROGRESS, "any order")
	assert_eq(p.tick(3.0), QuestPuzzle.Result.NOTHING)
	assert_true(p.time_left() > 1.9 and p.time_left() < 2.1)
	assert_eq(p.tick(2.5), QuestPuzzle.Result.RESET, "too slow")
	p.press(0)
	assert_eq(p.press(1), QuestPuzzle.Result.SOLVED)


func test_puzzle_steps_are_validated() -> void:
	var ok := [{"id": "p", "kind": "sequence", "label": "Pull", "parts": ["a", "b"], "clue": "a then b", "hazards": 1, "hazard_look": "blade"}]
	assert_eq(QuestLog.validate(ok, false, false, "t"), PackedStringArray())
	var bad := [{"id": "p", "kind": "timed", "label": "Run", "parts": ["a"], "hazards": 3, "at": "vault"}]
	assert_eq(QuestLog.validate(bad, false, false, "t").size(), 5, "%s" % [QuestLog.validate(bad, false, false, "t")])


## Playtest 2026-12-31: "how am I meant to know the order other than they show on the map?"
func test_a_clue_stays_with_its_puzzle() -> void:
	var log := QuestLog.from_steps([{"id": "p", "kind": "sequence", "label": "Pull", "parts": ["a", "b"], "clue": "a then b"}])
	assert_eq(log.rows()[0].clue, "", "not before it's read")
	log.clues["p"] = true
	assert_eq(log.rows()[0].clue, "a then b", "the HUD and the pause menu keep it")
	log.complete("p")
	assert_eq(log.rows()[0].clue, "", "until the puzzle is done")


func test_a_clue_stone_and_a_winched_gate_need_a_campaign_map() -> void:
	var steps := [
		{"id": "p", "kind": "sequence", "label": "Light", "look": "sun_lamp", "parts": ["a", "b"], "clue": "a then b", "clue_look": "sundial"},
		{"id": "w", "kind": "use", "label": "Wind", "look": "windlass", "gate": true, "requires": ["p"]}]
	assert_eq(QuestLog.validate(steps, false, false, "t", true), PackedStringArray())
	assert_eq(QuestLog.validate(steps, false, false, "t").size(), 2, "a generated floor has no place for them")
	assert_true(QuestLog.cell_keys(steps[0]).has("p@clue") and QuestLog.cell_keys(steps[1]).has("w@gate"), "the map has to mark both")


func _check_placement(org_id: StringName, seasons: Array) -> void:
	var org := GameContent.org(org_id)
	var locked := 0
	var puzzles := 0
	var hazards := 0
	for season: int in seasons:
		var story := StoryBook.load_for(org.id, season)
		for depth in range(1, story.floors(org) + 1):
			var steps := story.steps(depth)
			if steps.is_empty():
				continue
			for s in 3:
				var gen := FloorGenerator.new(story.biome_for(org, depth), org)
				gen.boss_floor = story.is_boss_floor(org, depth)
				gen.size_mult = story.floor_size
				gen.quest_steps = steps
				var plan := gen.generate(depth, 500 + s)
				var where := "%s season %d depth %d seed %d" % [org_id, season, depth, 500 + s]
				assert_true(plan.validate().is_empty(), "%s: %s" % [where, plan.validate()])
				for st: Dictionary in steps:
					assert_true(plan.quest_cells.has(str(st.id)), "%s: step %s placed" % [where, st.id])
					if QuestLog.PUZZLE_KINDS.has(str(st.kind)):
						puzzles += 1
						for i in range(1, (st.parts as Array).size()):
							assert_true(plan.quest_cells.has("%s#%d" % [st.id, i]), "%s: puzzle %s part %d placed" % [where, st.id, i])
						for h in plan.hazards:
							hazards += 1
							assert_true(plan.layout().is_walkable(h.a) and plan.layout().is_walkable(h.b), "%s: hazard track on floor" % where)
				for l in plan.locks:
					assert_true(plan.layout().is_walkable(l.approach), "%s: you unlock the door from open floor, not from inside it" % where)
					locked += 1
					for room_pack in plan.packs:
						assert_true(int(room_pack.room) != int(l.room), "%s: nobody waits inside the locked room" % where)
				var again := gen.generate(depth, 500 + s)
				assert_eq(again.fingerprint(), plan.fingerprint(), "%s: deterministic" % where)
	assert_true(locked > 0, "%s: some floor locks its vault" % org_id)
	assert_true(puzzles > 0 and hazards > 0, "%s: some floor has a puzzle with a hazard (%d, %d)" % [org_id, puzzles, hazards])


func test_quests_dont_move_floors_without_them() -> void:
	# Velocorp has no quest steps: its floors are exactly what they were.
	var org := GameContent.org(&"velocorp")
	var plain := FloorGenerator.new(org.biome_for(1), org).generate(1, 77)
	var gen := FloorGenerator.new(org.biome_for(1), org)
	gen.quest_steps = []
	assert_eq(gen.generate(1, 77).fingerprint(), plain.fingerprint())


func test_every_set_gets_moving_hazards_from_floor_two() -> void:
	var dir := DirAccess.open("res://data/biomes")
	var org: OrgDefinition = load("res://data/orgs/velocorp.tres")
	for file in dir.get_files():
		if not file.ends_with(".tres"):
			continue
		var biome: BiomeDefinition = load("res://data/biomes/" + file)
		if biome.hazards_per_floor <= 0:
			continue
		assert_true(FloorGenerator.new(biome, org).generate(1, 31).hazards.is_empty(), "%s: no hazards on floor 1" % file)
		var placed := 0
		for s in 6:
			var plan := FloorGenerator.new(biome, org).generate(3, 40 + s)
			var layout := plan.layout()
			var start_room := plan.room_at(plan.start_cell)
			for h: Dictionary in plan.hazards:
				placed += 1
				assert_eq(str(h.look), biome.hazard_look, "%s: hazard look" % file)
				assert_true(layout.is_walkable(h.a) and layout.is_walkable(h.b), "%s seed %d: track on floor" % [file, 40 + s])
				assert_true(plan.room_at(h.a) != start_room, "%s seed %d: not in the start room" % [file, 40 + s])
		assert_true(placed >= 4, "%s: hazards placed on most floors (%d in 6)" % [file, placed])


func test_no_quest_step_hides_behind_the_boss_gates() -> void:
	# The gates stay shut until the quest is done, so a step beyond them is a floor nobody can finish
	# (Gravemark season 2 floor 5 dealt one in six of these until 2026-12-21; seed 2 was the first).
	var org := GameContent.org(&"gravemark")
	var story := StoryBook.load_for(org.id, 2)
	for s in [2, 6, 11, 12]:
		var gen := FloorGenerator.new(story.biome_for(org, 5), org)
		gen.boss_floor = true
		gen.with_guild = story.has_guild(org, 5)
		gen.with_green_room = story.has_green_room(org, 5)
		gen.quest_steps = story.steps(5)
		var plan := gen.generate(5, s)
		assert_eq(plan.validate(), PackedStringArray(), "seed %d" % s)
		var reach := FloorPlan._reachable(plan.layout(), plan.start_cell, plan.arena_cells())
		for st: Dictionary in story.steps(5):
			assert_true(reach.has(plan.quest_cells[str(st.id)]), "seed %d: %s is on this side of the gates" % [s, st.id])


func test_every_crate_can_be_pushed_home() -> void:
	var open := func(c: Vector2i) -> bool: return c.x >= 0 and c.y >= 0 and c.x < 8 and c.y < 7
	var area := CratePuzzle.area_in(Rect2i(0, 0, 8, 7), open)
	assert_eq(area.size(), 30, "crates keep a cell clear of the walls")
	var p := CratePuzzle.create([Vector2i(2, 2), Vector2i(3, 2)] as Array[Vector2i], [Vector2i(5, 4), Vector2i(1, 1)] as Array[Vector2i], area)
	assert_false(p.push(0, Vector2i.RIGHT), "another crate is in the way")
	assert_false(p.can_push(1, Vector2i.RIGHT), "nobody can stand where the other crate is")
	var pushes := 0
	while not p.solved() and pushes < 40:
		var next := p.next_push()
		assert_true(p.push(int(next.crate), next.dir), "the plan's push works")
		pushes += 1
	assert_true(p.solved(), "solved in %d pushes" % pushes)
	assert_true(p.next_push().is_empty() and not p.push(0, Vector2i.UP), "and then it stays put")
	# The two crates on each other's plates: one has to step aside.
	var swap := CratePuzzle.create([Vector2i(2, 2), Vector2i(4, 3)] as Array[Vector2i], [Vector2i(4, 3), Vector2i(2, 2)] as Array[Vector2i], area)
	pushes = 0
	while not swap.solved() and pushes < 60:
		var next := swap.next_push()
		swap.push(int(next.crate), next.dir)
		pushes += 1
	assert_true(swap.solved(), "swapped crates sort themselves out")


func test_a_beam_turns_corners_until_it_hits() -> void:
	var open := func(c: Vector2i) -> bool: return c.x >= 0 and c.y >= 0 and c.x < 12 and c.y < 12
	var mirrors: Array[Vector2i] = [Vector2i(6, 1), Vector2i(6, 7)]
	var p := BeamPuzzle.create(Vector2i(1, 1), mirrors, Vector2i(2, 7), 3)
	assert_eq(p.answer.size(), 2)
	assert_false(p.trace(open).hit, "it never starts solved")
	var turns := 0
	while p.next_mirror() >= 0:
		p.turn(p.next_mirror())
		turns += 1
	assert_true(turns >= 2 and turns <= 6, "each mirror needs one to three turns (%d)" % turns)
	var light := p.trace(open)
	assert_true(light.hit)
	assert_eq(light.points, [Vector2i(1, 1), Vector2i(6, 1), Vector2i(6, 7), Vector2i(2, 7)] as Array[Vector2i])
	p.turn(0)
	assert_false(p.trace(open).hit, "one mirror off is enough to miss")
	p.finish()
	var walled := func(c: Vector2i) -> bool: return open.call(c) and c != Vector2i(6, 4)
	assert_false(p.trace(walled).hit, "a wall stops it")
	assert_true(BeamPuzzle.solution(Vector2i(1, 1), mirrors, Vector2i(3, 9)).is_empty(), "pieces out of line have no answer")
	assert_eq(BeamPuzzle.bounce(0, Vector2i.RIGHT), Vector2i.ZERO, "no light off its back")


## Something heavy in the light: turning the mirrors isn't enough until it's shoved out, and it can be shoved back.
func test_a_blocker_has_to_leave_the_light() -> void:
	var open := func(c: Vector2i) -> bool: return c.x >= 0 and c.y >= 0 and c.x < 12 and c.y < 12
	var mirrors: Array[Vector2i] = [Vector2i(8, 3)]
	var p := BeamPuzzle.create(Vector2i(1, 3), mirrors, Vector2i(8, 9), 3)
	p.turns = p.answer.duplicate()
	assert_true(p.trace(open).hit)
	var stood := Vector2i(4, 3)
	var pieces: Array = [p.lamp, p.eye] + mirrors
	p.blocker = CratePuzzle.create_blocker(stood, CratePuzzle.blocker_area(stood, pieces, open), BeamPuzzle.path_cells(p.lamp, mirrors, p.eye))
	assert_false(p.trace(open).hit, "it stops the light")
	assert_eq(p.trace(open).points[-1], Vector2i(3, 3), "just short of it")
	assert_true(p.blocker.push(0, Vector2i.RIGHT), "it goes along the light too")
	assert_false(p.blocker.solved(), "but that's still in the way")
	assert_true(p.blocker.push(0, Vector2i.DOWN))
	assert_true(p.blocker.solved())
	assert_true(p.trace(open).hit)
	assert_true(p.blocker.push(0, Vector2i.UP), "it can be shoved back in")
	assert_false(p.trace(open).hit)
	var next := p.blocker.next_push()
	assert_true(not next.is_empty() and p.blocker.solvable(), "and the bots know the way out")
	p.finish()
	assert_true(p.trace(open).hit, "a floor resumed after it was solved has it out of the way")
	var step := {"id": "l", "kind": "beam", "label": "Light", "look": "mirror", "parts": ["a"], "blocker": {"name": "", "look": "f_haystack"}}
	assert_false(QuestLog.validate([step], false, false, "t").is_empty(), "a blocker has a name")
	step.blocker.name = "Haystack"
	assert_eq(QuestLog.validate([step], false, false, "t"), PackedStringArray())


## Both new kinds, dropped on every set: the generator finds them room, they can be solved, and nothing the
## room is dressed with stands in the way.
func test_push_and_beam_puzzles_fit_every_set() -> void:
	var steps := [
		{"id": "c", "kind": "push", "label": "Push", "look": "archive_box", "parts": ["a", "b"], "at": "far", "hazards": 1, "hazard_look": "cart"},
		{"id": "l", "kind": "beam", "label": "Light", "look": "mirror", "parts": ["a", "b"], "blocker": {"name": "Box", "look": "archive_box"}, "at": "combat"},
	]
	assert_eq(QuestLog.validate(steps, false, false, "t"), PackedStringArray())
	var org: OrgDefinition = load("res://data/orgs/velocorp.tres")
	for file in DirAccess.get_files_at("res://data/biomes"):
		if not file.ends_with(".tres"):
			continue
		var biome: BiomeDefinition = load("res://data/biomes/" + file)
		for s in 3:
			var gen := FloorGenerator.new(biome, org)
			gen.quest_steps = steps
			var plan := gen.generate(2, 900 + s)
			var where := "%s seed %d" % [file, 900 + s]
			assert_eq(plan.validate(), PackedStringArray(), where)
			_check_boards(plan, steps, where)


func _check_boards(plan: FloorPlan, steps: Array, where: String) -> void:
	var lay := plan.layout()
	var solid := {}
	for p in plan.props:
		if FloorPlan.SOLID_PROPS.has(p.kind):
			solid[p.cell] = true
	for st: Dictionary in steps:
		var parts := QuestLog.part_cells(st, plan.quest_cells)
		if str(st.kind) == "push":
			assert_eq(parts.size(), (st.parts as Array).size(), "%s: %s has its crates" % [where, st.id])
			var pads: Array[Vector2i] = []
			for i in parts.size():
				pads.append(plan.quest_cells["%s@%d" % [st.id, i]])
			var board := CratePuzzle.create(parts, pads, plan.quest_areas[str(st.id)])
			for c: Vector2i in board.area:
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						var n := c + Vector2i(dx, dy)
						assert_true(lay.is_walkable(n) and not solid.has(n), "%s: %s keeps clear of %s" % [where, st.id, n])
			var pushes := 0
			while not board.solved() and pushes < 80:
				var next := board.next_push()
				if next.is_empty():
					break
				board.push(int(next.crate), next.dir)
				pushes += 1
			assert_true(board.solved() and pushes >= 3 * parts.size(), "%s: %s is solvable and takes a few pushes (%d)" % [where, st.id, pushes])
		elif str(st.kind) == "beam":
			var beam := BeamPuzzle.create(plan.quest_cells["%s@lamp" % st.id], parts, plan.quest_cells["%s@eye" % st.id])
			if st.has("blocker"):
				var path := BeamPuzzle.path_cells(beam.lamp, parts, beam.eye)
				beam.blocker = CratePuzzle.create_blocker(plan.quest_cells["%s@blocker" % st.id], plan.quest_areas[str(st.id)], path)
				beam.turns = beam.answer.duplicate()
				assert_false(beam.trace(lay.is_walkable).hit, "%s: %s's blocker stands in the light" % [where, st.id])
				assert_true(beam.blocker.solvable(), "%s: %s's blocker can be shoved aside" % [where, st.id])
				for c: Vector2i in beam.blocker.area:
					assert_true(lay.is_walkable(c) and not solid.has(c), "%s: %s's blocker has room at %s" % [where, st.id, c])
			beam.finish()
			assert_true(beam.trace(lay.is_walkable).hit, "%s: %s's light reaches its target" % [where, st.id])
			for c in BeamPuzzle.path_cells(beam.lamp, beam.mirrors, beam.eye):
				assert_false(solid.has(c), "%s: nothing stands in %s's light" % [where, st.id])


## A campaign map runs the same steps, placed by the map's own marks (CampaignMap.steps / step_marks).
func test_a_campaign_map_can_have_a_quest() -> void:
	var m := CampaignMap.new()
	m.id = &"steps"
	m.biome = &"grounds"
	var path := "user://test_campaign_steps.txt"
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("\n".join(PackedStringArray([
		"##############################",
		"#S...........#...............#",
		"#............#..L.....M......#",
		"#...K........#...............#",
		"#............+...............#",
		"#.....Q......#...............#",
		"#............#........E......#",
		"#......n.....#...............#",
		"#.................R..........#",
		"#............#...............#",
		"###########################HH#",
		"#............................#",
		"#...X.............D..........#",
		"#............................#",
		"##############################"])))
	f.close()
	m.rows_file = path
	m.steps = [
		{"id": "ask", "kind": "talk", "label": "Ask"},
		{"id": "crate", "kind": "push", "label": "Push", "look": "k_barrel", "parts": ["Barrel"], "requires": ["ask"]},
		{"id": "light", "kind": "beam", "label": "Light", "look": "mirror", "parts": ["Mirror"]},
		{"id": "rope", "kind": "find", "label": "Rope", "item": "Rope", "icon": "soap", "main": false},
		{"id": "gate", "kind": "use", "label": "Open", "verb": "Open", "lock": true, "at": "vault", "requires": ["crate", "light"]},
		{"id": "deed", "kind": "read", "label": "Read", "requires": ["gate"], "prop": {"kind": "deed", "title": "Deed", "text": "All of it."}},
	]
	m.step_marks = {"K": "crate", "Q": "crate@0", "L": "light@lamp", "M": "light", "E": "light@eye", "R": "rope", "H": "gate", "D": "deed"}
	assert_eq(m.validate(), PackedStringArray())
	var plan := m.to_plan()
	assert_eq(plan.quest_cells["ask"], plan.npc_cell)
	assert_eq(plan.locks.size(), 1)
	assert_eq((plan.locks[0].runs[0] as Array).size(), 2, "touching marks are one doorway")
	assert_eq(plan.locks[0].approach, Vector2i(27, 9), "you open it from this side")
	_check_boards(plan, m.steps, "campaign")
	m.step_marks = {"K": "crate", "Q": "crate@0", "L": "light@lamp", "E": "light", "M": "light@eye", "R": "rope", "H": "gate"}
	var errors := " ".join(m.validate())
	assert_true(errors.contains("unknown map char 'D'"), errors)
	m.step_marks["D"] = "deeds"
	errors = " ".join(m.validate())
	assert_true(errors.contains("which no step uses") and errors.contains("nothing on the map is marked 'deed'"), errors)
	m.step_marks["D"] = "deed"
	errors = " ".join(m.validate())
	assert_true(errors.contains("must line up"), errors)


func test_campaign_steps_last_until_the_exit() -> void:
	var c := CampaignState.create(5, GameContent.org(&"gravemark"))
	c.map_quest(&"old_lab")["quest"] = ["ask"]
	var back := CampaignState.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	assert_eq(back.map_quest(&"old_lab").quest, ["ask"], "done steps are in the save")
	back.travel(CampaignState.HUB)
	assert_eq(back.map_quest(&"old_lab").quest, ["ask"], "and outlast a trip to the hub")
	back.clear_map(&"old_lab")
	assert_true(back.map_quest(&"old_lab").is_empty(), "the exit clears them")


## Matt, 2026-12-28: quest items should look like items, not generic keys.
func test_every_quest_item_has_its_own_picture() -> void:
	var used := {}
	var lists := {}
	for story in StoryBook.all():
		for depth in range(1, story.chapters.size() + 1):
			lists["%s %s F%d" % [story.org, story.title, depth]] = story.steps(depth)
			var prop: Dictionary = story.chapter(depth).get("prop", {})
			assert_true(QuestLog.validate_doc_icon(prop, "x").is_empty(), "%s floor %d: its document has a picture" % [story.org, depth])
	for file in DirAccess.get_files_at("res://data/campaign"):
		if file.ends_with(".tres"):
			lists[file] = (load("res://data/campaign/" + file) as CampaignMap).steps
	for where: String in lists:
		var log := QuestLog.from_steps(lists[where])
		for s in log.steps:
			if str(s.get("item", "")) == "":
				continue
			var icon := log.icon(str(s.id))
			assert_true(QuestItemArtMeta.RECTS.has(icon), "%s: %s has a picture" % [where, s.item])
			assert_eq(str(used.get(icon, s.item)), str(s.item), "%s: no two items share a picture (%s)" % [where, icon])
			used[icon] = str(s.item)
	assert_true(used.size() > 20, "found the items (%d)" % used.size())


func test_an_item_is_carried_until_it_is_used() -> void:
	var log := QuestLog.from_steps([
		{"id": "key", "kind": "find", "label": "Find", "item": "Study Key", "icon": "study_key"},
		{"id": "mug", "kind": "find", "label": "Mug", "item": "Mug", "icon": "foreman_mug", "main": false},
		{"id": "door", "kind": "use", "label": "Unlock the study", "requires": ["key"]},
		{"id": "read", "kind": "read", "label": "Read", "requires": ["door"], "prop": {"kind": "letter", "title": "t", "text": "x"}},
	])
	assert_true(log.carried().is_empty(), "nothing yet")
	assert_eq(str(log.card("key").note), "For: Unlock the study", "the card says what it's for")
	assert_true(log.card("door").is_empty(), "a door is not an item")
	var told := QuestLog.from_steps([{"id": "k", "kind": "find", "label": "Find it", "item": "Key", "icon": "study_key", "about": "A key. It opens things."}])
	assert_eq(str(told.card("k").about), "A key. It opens things.", "the System AI's description goes on the card")
	assert_true("\n".join(QuestLog.validate([{"id": "d", "kind": "use", "label": "Open", "about": "A door."}], false, false, "x")).contains("about describes"),
		"only an item has one")
	log.complete("key")
	log.complete("mug")
	assert_eq(log.carried().size(), 2)
	log.complete("door")
	assert_eq(log.carried().size(), 1, "the key is spent")
	assert_eq(str(log.carried()[0].item), "Mug", "a keepsake stays")
	assert_eq(log.icon("read"), &"doc_letter", "a document is drawn as its kind")


func test_an_item_without_a_picture_is_refused() -> void:
	var step := {"id": "a", "kind": "find", "label": "Find", "item": "Spoon", "at": "far"}
	assert_false(QuestLog.validate([step], false, false, "t").is_empty(), "an item needs an icon")
	step["icon"] = "no_such_icon"
	assert_false(QuestLog.validate([step], false, false, "t").is_empty(), "the icon has to be painted")
	step["icon"] = "soap"
	assert_true(QuestLog.validate([step], false, false, "t").is_empty(), "and then it's fine")
