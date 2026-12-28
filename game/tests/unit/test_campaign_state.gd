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


func test_old_or_broken_saves_are_ignored() -> void:
	assert_true(CampaignState.from_dict({"version": 0}) == null)
	assert_true(CampaignState.from_dict({"version": CampaignState.VERSION, "run": "nope"}) == null)


func test_quest_file_is_valid() -> void:
	assert_eq(CampaignQuests.validate(), PackedStringArray())


func test_tickets_accept_advance_and_pay() -> void:
	var c := _campaign()
	assert_eq(CampaignQuests.offer_for(c, "warden"), "hedge_cull", "the first ticket is on offer")
	assert_true(CampaignQuests.accept(c, "hedge_cull"))
	assert_false(CampaignQuests.accept(c, "hedge_cull"), "once")
	var goal: Dictionary = CampaignQuests.def("hedge_cull").goal
	assert_eq(CampaignQuests.record_kill(c, &"camp", StringName(str(goal.kill))).size(), 0, "kills elsewhere don't count")
	assert_eq(CampaignQuests.record_kill(c, StringName(str(goal.map)), &"chapel_bell").size(), 0, "other kinds don't count")
	var ready: Array[String] = []
	for i in int(goal.count):
		ready = CampaignQuests.record_kill(c, StringName(str(goal.map)), StringName(str(goal.kill)))
	assert_eq(ready, ["hedge_cull"] as Array[String])
	assert_eq(CampaignQuests.rows(c)[0].state, "ready")
	assert_true(int(CampaignQuests.turn_in(c, "hedge_cull").get("gold", 0)) > 0)
	assert_true(CampaignQuests.turn_in(c, "hedge_cull").is_empty(), "paid once")
	assert_eq(CampaignQuests.offer_for(c, "warden"), "bell_silence", "the follow-up opens")
	assert_true(c.save(PATH))
	assert_eq(CampaignQuests.state(CampaignState.load_from(PATH), "hedge_cull"), "done", "tickets are saved")
	CampaignState.delete_save(PATH)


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
	assert_eq(CampaignState.story_order().back(), &"pumping_station", "gate maps come in the order they open")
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
