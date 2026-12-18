extends TestCase
## Quest steps (docs/QUEST_PLAN.md): QuestLog rules, the story validator and where the generator puts them.

const STEPS := [
	{"id": "talk", "kind": "talk", "label": "Ask"},
	{"id": "key", "kind": "find", "label": "Find the key", "item": "Key", "requires": ["talk"]},
	{"id": "door", "kind": "use", "label": "Unlock", "requires": ["key"], "lock": true, "at": "vault"},
	{"id": "read", "kind": "read", "label": "Read", "requires": ["door"], "at": "vault"},
	{"id": "tin", "kind": "find", "label": "Side", "item": "Tin", "main": false},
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


func _check_placement(org_id: StringName, seasons: Array) -> void:
	var org := GameContent.org(org_id)
	var locked := 0
	for season: int in seasons:
		var story := StoryBook.load_for(org.id, season)
		for depth in range(1, story.floors(org) + 1):
			var steps := story.steps(depth)
			if steps.is_empty():
				continue
			for s in 3:
				var gen := FloorGenerator.new(story.biome_for(org, depth), org)
				gen.boss_floor = story.is_boss_floor(org, depth)
				gen.quest_steps = steps
				var plan := gen.generate(depth, 500 + s)
				var where := "%s season %d depth %d seed %d" % [org_id, season, depth, 500 + s]
				assert_true(plan.validate().is_empty(), "%s: %s" % [where, plan.validate()])
				for st: Dictionary in steps:
					assert_true(plan.quest_cells.has(str(st.id)), "%s: step %s placed" % [where, st.id])
				for l in plan.locks:
					locked += 1
					for room_pack in plan.packs:
						assert_true(int(room_pack.room) != int(l.room), "%s: nobody waits inside the locked room" % where)
				var again := gen.generate(depth, 500 + s)
				assert_eq(again.fingerprint(), plan.fingerprint(), "%s: deterministic" % where)
	assert_true(locked > 0, "%s: some floor locks its vault" % org_id)


func test_quests_dont_move_floors_without_them() -> void:
	# Velocorp has no quest steps: its floors are exactly what they were.
	var org := GameContent.org(&"velocorp")
	var plain := FloorGenerator.new(org.biome_for(1), org).generate(1, 77)
	var gen := FloorGenerator.new(org.biome_for(1), org)
	gen.quest_steps = []
	assert_eq(gen.generate(1, 77).fingerprint(), plain.fingerprint())
