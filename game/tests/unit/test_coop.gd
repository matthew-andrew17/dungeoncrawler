extends TestCase
## M7 local co-op: party scaling (health and pack sizes), co-op hype moments, retirement order and
## per-controller menu ownership.

const SEWERS := "res://data/biomes/sewers.tres"


func test_party_health_and_extra_counts() -> void:
	assert_almost(PartyScaling.health_mult(1), 1.0)
	assert_almost(PartyScaling.health_mult(0), 1.0, 0.0001, "no party counts as one")
	assert_almost(PartyScaling.health_mult(3), 1.0 + 2.0 * PartyScaling.HEALTH_PER)
	assert_eq(PartyScaling.extra_count(4, 1), 0, "solo packs are unchanged")
	assert_eq(PartyScaling.extra_count(1, 2), 0, "a lone enemy stays alone with two")
	assert_eq(PartyScaling.extra_count(4, 2), 1)
	assert_eq(PartyScaling.extra_count(4, 4), 3)
	for size in range(1, 8):
		assert_true(PartyScaling.extra_count(size, 4) >= PartyScaling.extra_count(size, 2), "more players never means fewer enemies")


func test_pack_extras_stand_on_free_floor_near_the_pack() -> void:
	var plan := FloorGenerator.new(load(SEWERS)).generate(3, 77)
	var layout := plan.layout()
	var solo := PartyScaling.taken_cells(plan)
	var extras_total := 0
	var members_total := 0
	var taken := PartyScaling.taken_cells(plan)
	for pack in plan.packs:
		var extras := PartyScaling.extras(pack, layout, 4, taken)
		members_total += pack.enemies.size()
		extras_total += extras.size()
		for e: Dictionary in extras:
			assert_true(layout.is_walkable(e.cell), "an extra stands on floor")
			assert_false(solo.has(e.cell), "an extra never shares a cell with the pack, the start or the stairs")
			assert_eq(e.kind, pack.enemies[0].kind, "extras copy the pack's cheapest member")
			var off: Vector2i = e.cell - (pack.anchor as Vector2i)
			assert_true(absi(off.x) <= PartyScaling.SPREAD and absi(off.y) <= PartyScaling.SPREAD, "an extra stands by its pack")
	assert_true(extras_total >= members_total / 2, "four contestants add at least half again (%d extras on %d)" % [extras_total, members_total])
	# Deterministic: the same floor and party give the same extras.
	var again := PartyScaling.taken_cells(plan)
	var first := PartyScaling.extras(plan.packs[0], layout, 4, again)
	var again2 := PartyScaling.taken_cells(plan)
	assert_eq(PartyScaling.extras(plan.packs[0], layout, 4, again2), first)
	assert_true(PartyScaling.extras(plan.packs[0], layout, 1, PartyScaling.taken_cells(plan)).is_empty(), "solo floors get no extras")


func test_assists_and_rescues() -> void:
	var coop := CoopMoments.new()
	coop.note_hit(10, 1, 0.0)
	coop.note_hit(10, 2, 1.0)
	coop.note_hit(10, 3, 4.5)
	assert_eq(coop.assists(10, 3, 4.5), [2] as Array[int], "only recent helpers other than the killer assist")
	assert_true(coop.assists(10, 3, 4.5).is_empty(), "a kill is paid once")
	coop.note_hit(11, 1, 0.0)
	assert_true(coop.assists(11, 1, 0.5).is_empty(), "a solo kill has no assists")
	assert_true(CoopMoments.is_rescue(1, 2, 0.2), "killing what was after a hurt teammate is a rescue")
	assert_false(CoopMoments.is_rescue(1, 2, 0.9), "a healthy teammate wasn't in trouble")
	assert_false(CoopMoments.is_rescue(1, 1, 0.1), "saving yourself isn't a rescue")
	for tag: StringName in [&"assist", &"tag_team", &"rescue"]:
		assert_true(HypeMeter.GAINS.get(tag, 0.0) > 0.0, "%s earns hype" % tag)
		assert_true(PatronDefinition.TAGS.has(tag), "patrons may like %s" % tag)


func test_every_played_contestant_retires() -> void:
	var run := RunState.new()
	run.player(0).merge({"source": PlayerInput.Source.ANY, "build": {"race": "human"}}, true)
	run.player(1).merge({"source": PlayerInput.Source.GAMEPAD, "device": 1, "build": {"race": "goblin"}}, true)
	run.player(2).merge({"source": PlayerInput.Source.BOT, "build": {"race": "human"}}, true)
	assert_eq(RunSummary.retiring(run), [0, 1] as Array[int], "people retire, bots don't")
	var bots := RunState.new()
	bots.player(0).merge({"source": PlayerInput.Source.BOT, "build": {"race": "human"}}, true)
	assert_eq(RunSummary.retiring(bots), [0] as Array[int], "an automated win still retires player 1")


func test_menus_answer_to_their_owner() -> void:
	var pad1 := InputEventJoypadButton.new()
	pad1.device = 1
	var pad0 := InputEventJoypadButton.new()
	pad0.device = 0
	var key := InputEventKey.new()
	var mouse := InputEventMouseButton.new()
	var G := PlayerInput.Source.GAMEPAD
	assert_true(MenuOwner.accepts(G, 1, pad1), "a pad player's menu takes their pad")
	assert_false(MenuOwner.accepts(G, 1, pad0), "...not another pad")
	assert_false(MenuOwner.accepts(G, 1, key), "...nor the keyboard")
	assert_true(MenuOwner.accepts(G, 1, mouse), "the mouse is shared")
	assert_true(MenuOwner.accepts(PlayerInput.Source.KEYBOARD_MOUSE, 0, key))
	assert_false(MenuOwner.accepts(PlayerInput.Source.KEYBOARD_MOUSE, 0, pad0))
	var others: Array[int] = [1]
	assert_true(MenuOwner.accepts(PlayerInput.Source.ANY, 0, pad0, others), "player 1 on any device takes pad 0")
	assert_true(MenuOwner.accepts(PlayerInput.Source.ANY, 0, key, others), "...and the keyboard")
	assert_false(MenuOwner.accepts(PlayerInput.Source.ANY, 0, pad1, others), "...but not a teammate's pad")
	assert_true(MenuOwner.accepts(PlayerInput.Source.ANY, 0, pad1), "solo, every pad works")
