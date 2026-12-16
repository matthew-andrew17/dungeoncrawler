extends TestCase
## The System AI's long arc (SystemArc, STORY_ARC_PLAN Part 2) and the Continuity secrets that feed the
## campaign from the seasons (ContinuitySecrets, Part 3).


func test_tables_are_valid() -> void:
	assert_eq(SystemArc.validate(), PackedStringArray())
	var seasons := {}
	for org in ["velocorp", "gravemark", "bureau"]:
		seasons[org] = StoryBook.season_count(StringName(org))
	assert_eq(ContinuitySecrets.validate(seasons), PackedStringArray())


func test_stages_follow_the_career_and_never_go_back() -> void:
	var p := Profile.new()
	p.persist = false
	assert_eq(p.arc_stage(), 0, "a new career is Compliance")
	p.seasons = SystemArc.IRREGULARITIES_SEASONS
	assert_eq(p.arc_stage(), 1, "a few seasons in, the slips start")
	p.series = {"velocorp": {"played": 2, "victories": 1, "best_floor": 5}, "gravemark": {"played": 1, "victories": 1, "best_floor": 6}}
	assert_eq(p.arc_stage(), 2, "a win on two shows opens the Audit")
	p.campaign_found = true
	assert_eq(p.arc_stage(), 3, "finding the Vat is the Finding")
	p.campaign_act = SystemArc.LAST_CALL_ACT
	assert_eq(p.arc_stage(), 4, "the campaign's second act is Last Call")
	var back := Profile.from_dict(p.to_dict())
	back.campaign_act = 0
	back.campaign_found = false
	back.series = {}
	assert_eq(back.arc_stage(), 4, "a stage reached stays reached (saved)")
	assert_eq(SystemArc.stage_from(0, 0, SystemArc.AUDIT_VAT_TALKS, false, 0), 2, "or the second Vat talk")
	Profile.arc_override = 1
	assert_eq(back.arc_stage(), 1, "--arc forces a stage")
	Profile.arc_override = -1


func test_the_stamp_gets_one_line_per_stage() -> void:
	var p := Profile.new()
	p.persist = false
	assert_eq(p.take_arc_stamp(), "", "Compliance has no addendum")
	p.seasons = SystemArc.IRREGULARITIES_SEASONS
	assert_eq(p.take_arc_stamp(), SystemArc.stamp_line(1))
	assert_eq(p.take_arc_stamp(), "", "once per stage")
	p.campaign_found = true
	assert_eq(p.take_arc_stamp(), SystemArc.stamp_line(3), "a skipped stage just takes the new one")


func test_moods_are_seeded_and_varied() -> void:
	var seen := {}
	for s in 40:
		var m := SystemArc.mood_for(s)
		assert_true(SystemArc.MOODS.has(m))
		assert_eq(m, SystemArc.mood_for(s), "same seed, same mood")
		seen[m] = true
	assert_eq(seen.size(), SystemArc.MOODS.size(), "every mood turns up")


func test_barks_filter_by_stage_and_mood_and_ration_arc_lines() -> void:
	var book := BarkBook.new()
	book.add({"speaker": "system", "barks": [
		{"event": "death", "lines": ["plain"]},
		{"event": "death", "arc_min": 1, "lines": ["slip"]},
		{"event": "death", "mood": "weary", "lines": ["sigh"]},
		{"event": "burn_kill", "arc_min": 2, "lines": ["Good. Again."]},
	]})
	var rng := RandomNumberGenerator.new()
	var seen := {}
	for i in 60:
		seen[book.line("system", "death", float(i), rng)] = true
	assert_eq(seen.keys(), ["plain"], "stage 0, no mood: only the plain line")
	assert_eq(book.line("system", "burn_kill", 0.0, rng), "", "no taste for fire before the Audit")
	book.stage = 2
	book.mood = "weary"
	seen = {}
	var slips := 0
	book.arc_budget = 1
	for i in 60:
		var l := book.line("system", "death", 100.0 + i, rng)
		seen[l] = true
		if l == "slip":
			slips += 1
	assert_true(seen.has("sigh") and seen.has("plain"), "mood lines join the pool")
	assert_eq(slips, 1, "one arc line per floor")
	book.arc_budget = 1
	assert_eq(book.line("system", "burn_kill", 1000.0, rng), "Good. Again.", "the Audit approves of fire")
	assert_eq(BarkBook.validate({"speaker": "system", "barks": [{"event": "death", "arc_min": 3, "arc_max": 1, "lines": ["x"]}]}).size(), 1)
	assert_eq(BarkBook.validate({"speaker": "system", "barks": [{"event": "death", "mood": "jolly", "lines": ["x"]}]}).size(), 1)
	assert_eq(BarkBook.validate({"speaker": "showrunner", "org": "velocorp", "barks": [{"event": "death", "arc_min": 1, "lines": ["x"]}]}).size(), 1,
		"arc lines are the System AI's")


func test_incident_reports_and_margin_notes_open_with_the_stages() -> void:
	assert_eq(SystemArc.reports(0).size(), 1)
	assert_eq(SystemArc.reports(4).size(), SystemArc.STAGE_COUNT)
	var noted := 0
	for i in 200:
		assert_eq(SystemArc.margin_note("item%d" % i, 4, 0), "", "no notes at Compliance")
		assert_eq(SystemArc.margin_note("item%d" % i, 0, 3), "", "no notes on common items")
		var n := SystemArc.margin_note("item%d" % i, 3, 2)
		assert_eq(n, SystemArc.margin_note("item%d" % i, 3, 2), "stable per item")
		if n != "":
			noted += 1
	assert_true(noted > 10 and noted < 90, "rare: %d of 200" % noted)


func test_secrets_hide_on_one_airing_and_are_filed_once() -> void:
	var p := Profile.new()
	p.persist = false
	assert_true(p.secret_wanted(&"velocorp", 2, 0).is_empty(), "Velocorp S2's first airing hides nothing")
	var code := p.secret_wanted(&"velocorp", 2, 1)
	assert_eq(str(code.get("id", "")), "board_code", "its first rerun hides the Board's code")
	assert_true(p.secret_wanted(&"velocorp", 2, 2).is_empty(), "only that rerun")
	assert_true(p.find_secret("board_code"))
	assert_false(p.find_secret("board_code"), "filed once")
	assert_true(p.secret_wanted(&"velocorp", 2, 1).is_empty(), "found secrets stop appearing")
	var back := Profile.from_dict(p.to_dict())
	assert_true(back.secrets.has("board_code"), "saved on the profile")
	for s in 20:
		var f := ContinuitySecrets.floor_for(s, 6)
		assert_true(f >= 2 and f <= 6)


func test_the_campaign_claims_each_secret_once() -> void:
	var c := CampaignState.create(5, load("res://data/orgs/gravemark.tres"))
	var found := {"board_code": true, "charter_entry": true}
	var got := c.claim_secrets(found)
	assert_eq(got.size(), 2)
	assert_true(c.flags.has("board_lift") and c.flags.has("charter_clue"), "their flags are set for later acts")
	assert_true(c.claim_secrets(found).is_empty(), "paid once")
	var back := CampaignState.from_dict(c.to_dict())
	assert_true(back.claimed.has("board_code") and back.flags.has("board_lift"), "saved with the campaign")


func test_secrets_lie_on_a_reachable_free_cell() -> void:
	for seed in [3, 7, 11, 19]:
		var plan := FloorGenerator.new(load("res://data/biomes/sewers.tres") as BiomeDefinition).generate(3, seed)
		var cell := ContinuitySecrets.pick_cell(plan)
		assert_true(cell.x >= 0 and plan.layout().is_walkable(cell), "seed %d: on the floor" % seed)
		assert_true(cell != plan.story_cell and cell != plan.start_cell and cell != plan.stairs_cell, "seed %d: on its own cell" % seed)
