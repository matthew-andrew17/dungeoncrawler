extends TestCase
## Campaign step C4: the campaign save (its own file, never the season's), Pods and travel.

const PATH := "user://test_campaign_save.json"


func _campaign() -> CampaignState:
	return CampaignState.create(7, load("res://data/orgs/gravemark.tres"))


func test_a_campaign_run_never_saves_as_a_season() -> void:
	var c := _campaign()
	assert_false(c.run.persist, "the inner run is never persisted on its own")
	assert_false(c.run.save(), "so RunDirector's floor saves skip it")
	assert_eq(c.map_id, CampaignState.FIRST_MAP)


func test_pods_checkpoint_per_map() -> void:
	var c := _campaign()
	assert_eq(c.pod_cell(c.map_id), Vector2i(-1, -1), "no Pod yet: wake at the start")
	c.activate_pod(&"test_grounds", Vector2i(13, 14))
	c.activate_pod(&"test_grounds", Vector2i(13, 14))
	assert_eq(c.pod_cell(&"test_grounds"), Vector2i(13, 14))
	assert_eq(c.pod_cell(&"elsewhere"), Vector2i(-1, -1), "a Pod only counts on its own map")
	assert_eq(c.pods.size(), 1, "each Pod joins the network once")


func test_travel_brings_packs_back() -> void:
	var c := _campaign()
	(c.run.checkpoint.dead as Array).append("3:0")
	c.travel(&"test_grounds")
	assert_eq((c.run.checkpoint.dead as Array).size(), 0, "leaving and coming back restocks the map")


func test_save_round_trip() -> void:
	var c := _campaign()
	c.activate_pod(&"test_grounds", Vector2i(5, 6))
	c.run.player(0).gold = 321
	c.corpses = {"0": {"map": "test_grounds", "x": 12.0, "y": 34.0, "held": {"equipment": {}, "bag": []}}}
	assert_true(c.save(PATH))
	var back := CampaignState.load_from(PATH)
	assert_true(back != null)
	assert_eq(back.map_id, c.map_id)
	assert_eq(back.pod_cell(&"test_grounds"), Vector2i(5, 6))
	assert_eq(int(back.run.player(0).gold), 321)
	assert_eq(str(back.corpses["0"].map), "test_grounds", "an unrecovered corpse survives a quit")
	assert_false(back.run.persist)
	CampaignState.delete_save(PATH)
	assert_false(CampaignState.has_save(PATH))


func test_a_body_waits_only_where_there_is_one() -> void:
	var c := _campaign()
	assert_false(c.body_waiting(0), "nobody has died")
	var item := LootRoller.make_basic(GameContent.item_bases().values()[0])
	var held := CorpseRules.held_to_dict({"equipment": {}, "bag": [item]})
	c.corpses = {"0": {"map": "test_grounds", "x": 1.0, "y": 2.0, "held": held}}
	assert_true(c.body_waiting(0), "gear on another map")
	assert_false(c.body_waiting(1), "somebody else's")
	c.corpses["0"].map = "a_map_since_removed"
	assert_false(c.body_waiting(0), "a place nobody can go back to doesn't stop the next body")
	c.corpses["0"] = {"map": "test_grounds", "held": {"equipment": {}, "bag": []}}
	assert_false(c.body_waiting(0), "nothing on it")


func test_old_or_broken_saves_are_ignored() -> void:
	assert_true(CampaignState.from_dict({"version": 0}) == null)
	assert_true(CampaignState.from_dict({"version": CampaignState.VERSION, "run": "nope"}) == null)


func test_quest_file_is_valid() -> void:
	assert_eq(CampaignQuests.validate(), PackedStringArray())


func test_tickets_close_on_the_last_kill() -> void:
	var c := _campaign()
	c.first_visit(CampaignState.HUB)
	assert_eq(CampaignQuests.offer_for(c, "warden"), "hedge_cull", "the first ticket is on offer")
	assert_true(CampaignQuests.accept(c, "hedge_cull"))
	assert_false(CampaignQuests.accept(c, "hedge_cull"), "once")
	var goal: Dictionary = CampaignQuests.def("hedge_cull").goal
	var grounds := StringName(str(goal.map))
	assert_eq(CampaignQuests.record_kill(c, &"camp", StringName(str(goal.kill))).size(), 0, "kills elsewhere don't count")
	assert_eq(CampaignQuests.record_kill(c, grounds, &"chapel_bell").size(), 0, "other kinds don't count")
	var closed: Array[String] = []
	for i in int(goal.count):
		assert_eq(CampaignQuests.open_on(c, grounds), ["hedge_cull"] as Array[String], "the exit waits for it")
		closed = CampaignQuests.record_kill(c, grounds, StringName(str(goal.kill)))
	assert_eq(closed, ["hedge_cull"] as Array[String], "the last kill closes it: nothing to carry back")
	assert_eq(CampaignQuests.open_on(c, grounds).size(), 0)
	assert_true(int(CampaignQuests.reward_of("hedge_cull").get("gold", 0)) > 0)
	assert_eq(CampaignQuests.offer_for(c, "warden"), "hedge_cull", "the Gatekeeper still wants to hear about it")
	CampaignQuests.tell(c, "hedge_cull")
	assert_eq(CampaignQuests.offer_for(c, "warden"), "bell_silence", "then has the next one")
	assert_true(c.save(PATH))
	assert_eq(CampaignQuests.state(CampaignState.load_from(PATH), "hedge_cull"), "done", "tickets are saved")
	CampaignState.delete_save(PATH)


## Matt's playtest (2026-12-28): "I had dangling quests from regions I had gone past."
func test_no_ticket_outlives_its_place() -> void:
	var c := _campaign()
	assert_eq(CampaignQuests.raise_for(c, &"wychwood_edge"), ["call_off_the_dogs"] as Array[String], "walking in raises the place's tickets")
	assert_eq(CampaignQuests.raise_for(c, &"wychwood_edge").size(), 0, "once")
	assert_eq(CampaignQuests.raise_for(c, &"deep_wychwood"), ["ashby_warrant"] as Array[String])
	assert_eq(CampaignQuests.open_on(c, &"deep_wychwood", true).size(), 0, "a ticket for the boss can't hold the boss's own gates")
	# An older save: one ticket never handed in, one left open on a map long since cleared.
	var old := _campaign()
	old.quests = {"hedge_cull": {"state": "ready", "count": 6}, "call_off_the_dogs": {"state": "active", "count": 2}, "mole_control": {"state": "active", "count": 1}}
	old.flags["cleared:wychwood_edge"] = true
	var settled := CampaignQuests.settle(old)
	settled.sort()
	assert_eq(settled, ["call_off_the_dogs", "hedge_cull"] as Array[String], "both close, and are paid")
	assert_eq(CampaignQuests.state(old, "mole_control"), "active", "the farm is still ahead")
	assert_eq(CampaignQuests.raise_for(old, &"wychwood_edge").size(), 0, "no new work where you've finished")


## Every ticket can be done where it's raised, with some to spare.
func test_every_ticket_has_enough_to_hunt() -> void:
	for id: String in CampaignQuests.all():
		var goal: Dictionary = CampaignQuests.def(id).goal
		var m := CampaignState.map(StringName(str(goal.map)))
		var set_def := m.set_for(load("res://data/biomes/%s.tres" % m.biome) as BiomeDefinition)
		var there := 0
		var plan := m.to_plan()
		if CampaignQuests.is_boss(id):
			there = 0 if plan.boss.is_empty() or String(set_def.boss.id) != str(goal.kill) else 1
		for pack: Dictionary in plan.packs:
			for e: Dictionary in pack.enemies:
				if String((set_def.enemies[e.kind] as EnemyDefinition).id) == str(goal.kill):
					there += 1
		assert_true(there >= int(goal.count), "%s: %d of %d on %s" % [id, there, int(goal.count), m.id])


func test_the_road_is_told_in_acts() -> void:
	var c := _campaign()
	assert_eq(CampaignState.part_label(&"camp") != "", true)
	for id in CampaignState.story_order():
		assert_false(CampaignState.act_of(id).is_empty(), "%s belongs to an act" % id)
	c.first_visit(CampaignState.HUB)
	for id: StringName in [&"test_grounds", &"wychwood_edge", &"deep_wychwood", &"hollow_hill", &"vask_lab"]:
		assert_eq(c.next_place(), id, "the camp points to the next place")
		assert_eq(c.gate_towards(CampaignState.HUB), id)
		c.first_visit(id)
		c.clear_map(id)
	assert_eq(c.gate_towards(CampaignState.HUB), &"lowfield", "then on to Act 2")


func test_the_camp_gates_open_one_by_one() -> void:
	var c := _campaign()
	assert_true(c.is_gate_open(&"test_grounds"), "the first gate is open from the start")
	assert_false(c.is_gate_open(&"wychwood_edge"), "the rest are locked")
	assert_eq(CampaignState.opener_of(&"wychwood_edge"), &"test_grounds", "the Grounds open the Wychwood gate")
	assert_eq(c.clear_map(&"test_grounds"), ["wychwood_edge"] as Array[String])
	assert_true(c.is_gate_open(&"wychwood_edge"))
	assert_eq(c.clear_map(&"test_grounds").size(), 0, "a gate opens once")


func test_deaths_go_home_once_the_camp_is_reached() -> void:
	var c := _campaign()
	assert_false(c.home_on_death(&"service_shaft"), "in the Prologue there's no camp yet")
	c.first_visit(CampaignState.HUB)
	assert_true(c.home_on_death(&"wychwood_edge"))
	assert_true(c.home_on_death(&"service_shaft"), "any death, any map")
	assert_false(c.home_on_death(CampaignState.HUB), "the camp is home already")


func test_a_gate_starts_its_map_at_the_start() -> void:
	var c := _campaign()
	c.activate_pod(&"wychwood_edge", Vector2i(4, 4))
	c.travel(CampaignState.HUB)
	assert_true(c.pod.is_empty(), "a Pod on another map no longer sets where you wake")
	c.activate_pod(CampaignState.HUB, Vector2i(5, 5))
	c.travel(&"wychwood_edge")
	assert_eq(c.pod_cell(CampaignState.HUB), Vector2i(5, 5), "the camp's Pod stays the way home")


func test_an_old_save_gets_the_gates_it_reached() -> void:
	var c := _campaign()
	var d := c.to_dict()
	d.version = 1
	d.erase("gates")
	d.flags = {"seen:wychwood_edge": true}
	var back := CampaignState.from_dict(d)
	assert_true(back != null and back.is_gate_open(&"test_grounds") and back.is_gate_open(&"wychwood_edge"))


func test_a_save_from_before_act_two_can_go_there() -> void:
	var c := _campaign()
	var d := c.to_dict()
	d.flags = {"seen:camp": true, "cleared:vask_lab": true}
	var back := CampaignState.from_dict(d)
	assert_true(back.is_gate_open(&"lowfield"), "Act 1 was already finished")
	assert_false(back.is_gate_open(&"thresh_farm"), "the village comes first")
	back.travel(&"lowfield")
	assert_true(back.is_gate_open(&"thresh_farm") and back.is_gate_open(&"camp"), "then its first road, and the way back")
	assert_false(back.is_gate_open(&"mill_hill"))


func test_a_save_from_before_act_three_can_go_there() -> void:
	var c := _campaign()
	var d := c.to_dict()
	d.flags = {"seen:camp": true, "seen:lowfield": true, "cleared:vask_lab": true, "cleared:pumping_station": true}
	var back := CampaignState.from_dict(d)
	assert_true(back.is_gate_open(&"ashgate"), "Act 2 was already finished")
	back.travel(&"ashgate")
	assert_true(back.is_gate_open(&"canal_quays") and back.is_gate_open(&"lowfield"), "then its first street, and the way back")
	assert_false(back.is_gate_open(&"market_ward"))


func test_each_map_has_a_hub_to_go_home_to() -> void:
	var c := _campaign()
	c.first_visit(&"camp")
	c.first_visit(&"lowfield")
	assert_eq(c.home_of(&"mill_hill"), &"lowfield")
	assert_eq(c.home_of(&"wychwood_edge"), &"camp", "a trip back to Act 1 ends in Act 1's camp")
	assert_eq(c.home_of(&"service_shaft"), &"lowfield", "anywhere else: the latest")
	assert_false(c.home_on_death(&"lowfield"))
	c.activate_pod(&"lowfield", Vector2i(5, 5))
	c.travel(&"mill_hill")
	assert_eq(c.pod_cell(&"lowfield"), Vector2i(5, 5), "the village's Pod stays the way home")


func test_a_homecoming_is_told_once() -> void:
	var c := _campaign()
	assert_true(c.homecoming(&"lowfield").is_empty(), "nothing has happened yet")
	c.clear_map(&"pumping_station")
	assert_true(c.homecoming(&"lowfield").size() > 2)
	assert_true(c.homecoming(&"lowfield").is_empty())


func test_travel_plays_at_the_maps_own_depth() -> void:
	var c := CampaignState.create(7, GameContent.org(&"gravemark"))
	c.travel(&"vask_lab")
	assert_eq(c.run.depth, CampaignState.map(&"vask_lab").depth, "loot, finishers and promotions read the map's depth")
	assert_false(c.run.is_final_floor())
	var old := c.to_dict()
	old.run["depth"] = 1
	assert_eq(CampaignState.from_dict(old).run.depth, c.run.depth, "a save from when every map was depth 1 is put right")


func test_journal_tells_the_story_in_order() -> void:
	var c := CampaignState.create(7, GameContent.org(&"gravemark"))
	assert_eq(CampaignState.story_order()[0], CampaignState.FIRST_MAP)
	assert_eq(CampaignState.story_order().back(), &"boards_tower", "gate maps come in the order they open")
	assert_eq(c.journal().size(), 1, "nothing you haven't reached")
	c.first_visit(c.map_id)
	var before: String = c.journal()[0].text
	c.clear_map(c.map_id)
	c.travel(&"old_lab")
	var rows := c.journal()
	assert_eq(rows.size(), 2)
	assert_true(rows[0].cleared and rows[0].text != before, "a cleared map says how it went")
	assert_true(rows[1].here and not rows[0].here)


func test_a_map_stays_explored() -> void:
	var c := _campaign()
	var camp := CampaignState.map(CampaignState.HUB)
	assert_true(c.explored_on(camp).is_empty(), "a new place is dark")
	var mask := PackedByteArray()
	mask.resize(2000)
	mask[7] = 1
	c.remember_explored(camp, mask)
	c.travel(&"test_grounds")
	assert_true(c.save(PATH))
	var back := CampaignState.load_from(PATH)
	assert_eq(back.explored_on(camp), mask, "what was seen is still on the map after a trip and a quit")
	assert_true(back.explored_on(CampaignState.map(&"test_grounds")).is_empty())
	back.explored["camp"]["rows"] = 1
	assert_true(back.explored_on(camp).is_empty(), "a map that has been redrawn since starts over")
	CampaignState.delete_save(PATH)


func test_a_side_place_brings_you_back_to_its_door() -> void:
	var c := _campaign()
	c.first_visit(CampaignState.HUB)
	c.travel(&"test_grounds")
	c.run.checkpoint.dead = ["pack_3"]
	c.run.checkpoint.broken = ["12,9"]
	c.enter_side(&"ice_house", Vector2i(84, 66))
	assert_eq(c.map_id, &"ice_house")
	assert_eq(c.run.checkpoint.dead, [], "the side place is its own")
	assert_eq(c.home_of(&"ice_house"), CampaignState.HUB, "a death in there goes home like one outside")
	assert_eq(c.next_place(), &"test_grounds", "and the story never waits for it")
	assert_true(c.save(PATH))
	var back := CampaignState.load_from(PATH)
	back.leave_side(&"ice_house", true)
	back.travel(&"test_grounds")
	assert_eq(back.wake_cell(&"test_grounds"), Vector2i(84, 66), "back at the door, even after a quit inside")
	assert_eq(back.run.checkpoint.dead, ["pack_3"], "with the level as it was left")
	assert_eq(back.run.checkpoint.broken, ["12,9"])
	assert_true(back.flags.has("cleared:ice_house") and back.away.is_empty())
	assert_eq(back.wake_cell(&"test_grounds"), Vector2i(-1, -1), "once")
	# Dying in there goes home, and the level starts over like any other.
	back.enter_side(&"ice_house", Vector2i(84, 66))
	back.travel(CampaignState.HUB)
	back.travel(&"test_grounds")
	assert_eq(back.run.checkpoint.dead, [])
	assert_eq(back.wake_cell(&"test_grounds"), Vector2i(-1, -1))
	CampaignState.delete_save(PATH)


func test_every_side_place_hangs_off_its_level() -> void:
	for id in CampaignState.story_order():
		var m := CampaignState.map(id)
		for side in m.sides:
			var to := CampaignState.map(side)
			assert_true(to != null and to.side_of == id and to.next_map == id, "%s leads back to %s" % [side, id])
			assert_eq(CampaignState.act_of(side), CampaignState.act_of(id))
			assert_true(CampaignState.part_label(side).contains("OFF "), CampaignState.part_label(side))
		if m.is_side():
			assert_true(CampaignState.map(m.side_of).sides.has(id), "%s has a door on %s" % [id, m.side_of])


## Levels are still being added between the ones that are there (docs/CAMPAIGN.md): a party that is past a new one is
## never sent back for it.
func test_a_level_added_behind_you_doesnt_hold_the_story() -> void:
	var order: Array[StringName] = [&"a", &"b", &"c", &"d"]
	assert_eq(CampaignState.next_in(order, {}), &"a")
	assert_eq(CampaignState.next_in(order, {"cleared:a": true}), &"b")
	assert_eq(CampaignState.next_in(order, {"cleared:a": true, "cleared:c": true}), &"d", "b is new, and behind them")
	assert_eq(CampaignState.next_in(order, {"cleared:d": true}), &"")
	var c := _campaign()
	c.first_visit(CampaignState.HUB)
	assert_eq(c.next_place(), &"test_grounds", "the Prologue is over once the camp is reached")
	c.map_id = &"a_level_that_was_cut"
	assert_true(c.save(PATH))
	assert_eq(CampaignState.load_from(PATH).map_id, CampaignState.HUB, "a place that's gone wakes you at the camp")
	CampaignState.delete_save(PATH)


func test_the_clock_counts_somebody_playing() -> void:
	var c := _campaign()
	c.travel(&"test_grounds")
	CampaignClock.tally(c, 0.5, 3.0)
	CampaignClock.tally(c, 0.5, 3.0)
	CampaignClock.tally(c, 0.5, CampaignClock.IDLE + 1.0)
	CampaignClock.tally(c, 40.0, 3.0)
	assert_eq(c.times, {"test_grounds": 1.0}, "not an empty chair, nor a closed laptop")
	assert_true(c.save(PATH))
	assert_eq(float(CampaignState.load_from(PATH).times["test_grounds"]), 1.0)
	CampaignState.delete_save(PATH)
	assert_eq(CampaignClock.words(20.0), "")
	assert_eq(CampaignClock.words(754.0), "12 min")
	assert_eq(CampaignClock.words(3905.0), "1 h 05 min")
