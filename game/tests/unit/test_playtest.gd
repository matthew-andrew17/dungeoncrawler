extends TestCase
## The human-like playtest bot's pure parts (HumanBrain) and what the report makes of its runs (PlaytestReport).


func _row(over: Dictionary = {}) -> Dictionary:
	var row := {"depth": 1, "place": "show floor 1", "skill": "regular", "class": "fighter", "result": "cleared", "time": 100.0, "level_in": 1,
		"level_out": 2, "gap": 0.0, "damage": 50, "bars": 0.5, "damage_by": {"rat": 17, "clerk": 17, "crow": 16}, "min_health": 0.45, "low_time": 0.0,
		"dry_time": 0.0, "half_dry": false, "close_calls": 0, "healed": {"orb": 10, "potion": 20, "other": 0}, "potions_in": 1, "potions_used": 1,
		"potions_got": 1, "gold_in": 0, "gold_got": 40, "gold_out": 5, "shop_had": 40, "shop_left": 5, "fights": 4, "fight_time": 50.0, "longest_quiet": 10.0,
		"kills": {"rat": {"n": 5, "time": 8.0, "boss": false}}, "casts": {}, "deaths": [], "tells": 5, "tells_missed": 1}
	row.merge(over, true)
	return row


func _report(rows: Array, outcome: String = "victory") -> PlaytestReport:
	var report := PlaytestReport.new()
	for i in rows.size():
		report.add("noise\n[play] %s\n[smoke] result=%s time=1s" % [JSON.stringify(rows[i]), outcome], i, str(rows[i]["class"]), "regular")
	return report


func _says(report: PlaytestReport, kind: String) -> bool:
	for line in report.findings():
		if line.begins_with(kind):
			return true
	return false


func _times(n: int, over: Dictionary = {}) -> Array:
	var out := []
	for i in n:
		out.append(_row(over))
	return out


func test_a_fair_floor_has_no_findings() -> void:
	var report := _report(_times(6))
	assert_eq(report.findings(), PackedStringArray(), "nothing stands out")
	assert_true(report.lines().size() > 5)


func test_no_way_to_heal_is_reported() -> void:
	var report := _report(_times(5, {"half_dry": true, "dry_time": 20.0, "potions_got": 0}))
	assert_true(_says(report, "NO HEALING"), "half dead and nothing to drink")
	assert_true(_says(report, "NO POTIONS EARLY"))


func test_walls_and_pushovers_are_reported() -> void:
	var death := {"at": 50.0, "by": {"rat": 5, "crow": 30}, "potions": 0, "near": 3, "last": "rat"}
	var hard := _report(_times(5, {"deaths": [death], "result": "run_over"}), "run_over")
	assert_true(_says(hard, "TOO HARD"))
	assert_true(_says(hard, "MAIN KILLER: crow"), "the one that did the damage, not the last scratch")
	assert_false(_says(hard, "TOO EASY"))
	assert_true(_says(_report(_times(5, {"min_health": 0.8})), "TOO EASY"))


func test_sponges_gold_and_classes_are_reported() -> void:
	assert_true(_says(_report(_times(5, {"kills": {"rat": {"n": 4, "time": 40.0, "boss": false}}})), "SPONGE: rat"))
	assert_true(_says(_report(_times(5, {"shop_had": 400, "shop_left": 390})), "NOTHING TO BUY"))
	assert_true(_says(_report(_times(5, {"kills": {"moth": {"n": 4, "time": 8.0, "boss": false}}})), "HARMLESS: moth"))
	var two := _times(4)
	two.append_array(_times(4, {"class": "bard", "result": "run_over"}))
	assert_true(_says(_report(two), "CLASS GAP: fighter"))


func test_a_lost_bot_is_not_a_hard_game() -> void:
	var report := _report(_times(6, {"result": "stuck", "min_health": 0.9}), "stuck")
	assert_false(_says(report, "TOO HARD"))
	assert_false(_says(report, "TOO EASY"))
	assert_true(report.lines()[1].contains("stuck"))


func test_few_runs_say_nothing() -> void:
	assert_eq(_report(_times(2, {"half_dry": true, "min_health": 0.9, "potions_got": 0})).findings().size(), 0)


func test_familiar_attacks_are_missed_less_but_never_perfectly() -> void:
	var fresh := HumanBrain.miss_chance(0.4, 0)
	assert_almost(fresh, 0.4)
	assert_true(HumanBrain.miss_chance(0.4, 5) < fresh)
	assert_true(HumanBrain.miss_chance(0.4, 1000) > 0.0)


func test_better_players_react_faster_and_miss_less() -> void:
	var c: Dictionary = HumanBrain.SKILLS[&"casual"]
	var r: Dictionary = HumanBrain.SKILLS[&"regular"]
	var e: Dictionary = HumanBrain.SKILLS[&"expert"]
	for key: String in ["react", "miss", "aim_error", "fumble", "skill_gap"]:
		assert_true(c[key] > r[key] and r[key] > e[key], "%s improves with skill" % key)
	assert_true(float(e.react) >= 0.18, "nobody reacts faster than a person can")


func test_exploring_heads_for_the_nearest_unseen_floor() -> void:
	var rows := PackedStringArray(["############", "#S.........#", "#..........#", "#..........#", "############"])
	var layout := ArenaLayout.new(rows)
	var centers := PackedVector2Array()
	var opaque := PackedByteArray()
	for y in rows.size():
		for x in rows[0].length():
			centers.append(Vector2(x, y) * 10.0)
			opaque.append(0)
	var grid := VisionGrid.new(rows[0].length(), rows.size(), centers, opaque)
	for y in rows.size():
		for x in 6:
			grid.states[grid.index(Vector2i(x, y))] = VisionGrid.EXPLORED
	var none: Array[Vector2i] = []
	var goal := HumanBrain.nearest_frontier(layout, grid, Vector2i(1, 2), none, {})
	assert_eq(goal.x, 5, "the edge of what has been seen")
	assert_true(grid.is_explored(goal), "never a cell it hasn't seen")
	grid.states.fill(VisionGrid.EXPLORED)
	assert_eq(HumanBrain.nearest_frontier(layout, grid, Vector2i(1, 2), none, {}), Vector2i(-1, -1), "nothing left to see")


func test_season_length_is_checked_against_the_billing() -> void:
	var row := {"time": 200.0, "words": 180, "billed": 30, "season": 1, "level_in": 1, "level_out": 2, "shop_left": 5}
	assert_almost(PlaytestReport.person_minutes([_row(row)]), (200.0 * PlaytestReport.PACE + 60.0 + PlaytestReport.LEVEL_SECONDS + PlaytestReport.SHOP_SECONDS) / 60.0)
	var report := _report(_times(4, row))
	assert_eq(report.lengths()["show season 1"].runs, 4)
	assert_true(_says(report, "WRONG LENGTH"), "seven minutes isn't thirty")
	row.billed = 7
	assert_false(_says(_report(_times(4, row)), "WRONG LENGTH"))
	assert_true(_report(_times(4, row), "run_over").lengths().is_empty(), "only a win shows the whole length")


## The bot walked into every straight and homing shot (2026-12-30: half of all damage on the test grounds was marsh lights).
func test_a_shot_on_its_way_is_seen_coming() -> void:
	var right := Vector2.RIGHT
	assert_almost(HumanBrain.shot_due(Vector2(85, 0), right, 170.0, 4.0, false), 0.5, 0.01, "straight at you")
	assert_almost(HumanBrain.shot_due(Vector2(85, 12), right, 170.0, 4.0, false), 0.5, 0.01, "near enough to clip you")
	assert_eq(HumanBrain.shot_due(Vector2(85, 30), right, 170.0, 4.0, false), INF, "it will miss")
	assert_eq(HumanBrain.shot_due(Vector2(-20, 0), right, 170.0, 4.0, false), INF, "it has gone by")
	assert_almost(HumanBrain.shot_due(Vector2(60, 60), right, 78.0, 5.0, true), 1.09, 0.01, "one that follows turns towards you")
	assert_eq(HumanBrain.shot_due(Vector2(2, 60), right, 78.0, 5.0, true), INF, "but not all the way round")


func test_a_persons_floors_read_like_the_bots() -> void:
	var mine := func(over: Dictionary) -> String: return JSON.stringify(_row({"skill": "person", "run": "7", "again": ["--depth=1"]}.merged(over, true)))
	var text := "\n".join([mine.call({}), "{half a line", mine.call({"depth": 2, "place": "show floor 2", "result": "victory"}), mine.call({}), mine.call({"depth": 2, "place": "show floor 2", "result": "left"})])
	var rows := PlaytestReport.person_rows(text)
	assert_eq(rows.size(), 4, "the line cut short is skipped")
	var report := PlaytestReport.new()
	report.add_person(rows)
	assert_eq(report.runs.size(), 2, "floor 1 starts a new run")
	assert_eq(report.runs[0].outcome, "victory")
	assert_true("\n".join(report.lines()).contains("show floor 2"))
	var bot := func(skill: String, bars: float, time: float) -> Dictionary:
		return {"skill": skill, "row": 0, "output": "[play] " + JSON.stringify(_row({"bars": bars, "time": time}))}
	var like := PlaytestReport.likeness(rows, [bot.call("casual", 3.0, 200.0), bot.call("regular", 0.6, 105.0), bot.call("expert", 0.1, 60.0)])
	assert_true(like[-1].begins_with("closest: the regular bot (only"), "\n".join(like))
