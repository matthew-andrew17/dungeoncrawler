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
	assert_true(c.save(PATH))
	var back := CampaignState.load_from(PATH)
	assert_true(back != null)
	assert_eq(back.map_id, c.map_id)
	assert_eq(back.pod_cell(&"test_grounds"), Vector2i(5, 6))
	assert_eq(int(back.run.player(0).gold), 321)
	assert_false(back.run.persist)
	CampaignState.delete_save(PATH)
	assert_false(CampaignState.has_save(PATH))


func test_old_or_broken_saves_are_ignored() -> void:
	assert_true(CampaignState.from_dict({"version": 0}) == null)
	assert_true(CampaignState.from_dict({"version": CampaignState.VERSION, "run": "nope"}) == null)
