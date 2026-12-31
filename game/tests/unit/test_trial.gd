extends TestCase
## The trial of what a branch adds or changes (TrialPlan, TrialReport; `dev.gd -- trial`).

const PLAN := preload("res://systems/progress/trial_plan.gd")
const REPORT := preload("res://systems/progress/trial_report.gd")


func test_a_diff_becomes_things() -> void:
	var things := PLAN.things(PackedStringArray(["A\tdata/enemies/marsh_wisp.tres", "M\tdata/skills/fireball.tres", "D\tdata/enemies/gone.tres",
		"M\tdata/campaign/maps/mill_hill_ground.txt", "M\tdata/campaign/mill_hill.tres", "M\tdata/campaign/quests.json", "M\tdata/barks/system.json"]))
	assert_eq(things, [{"kind": "enemy", "id": "marsh_wisp", "isnew": true}, {"kind": "skill", "id": "fireball", "isnew": false},
		{"kind": "map", "id": "mill_hill", "isnew": false}] as Array[Dictionary])


func test_only_the_seasons_that_differ() -> void:
	var before := '{"seasons": [{"season": 1, "title": "A"}, {"season": 2, "title": "B"}]}'
	var after := '{"seasons": [{"season": 1, "title": "A"}, {"season": 2, "title": "C"}, {"season": 3, "title": "D"}]}'
	assert_eq(PLAN.seasons_changed("bureau", before, after), [{"kind": "season", "id": "bureau s2", "isnew": false},
		{"kind": "season", "id": "bureau s3", "isnew": true}] as Array[Dictionary])


func test_every_mob_map_and_class_has_somewhere_to_be_tried() -> void:
	var kinds := {"enemy": "res://data/enemies", "class": "res://data/classes"}
	var brood: Array[String] = []
	for kind: String in kinds:
		for file in DirAccess.get_files_at(kinds[kind]):
			var id := file.get_basename()
			if PLAN.places({"kind": kind, "id": id, "isnew": true}).is_empty():
				brood.append(id)
	# Raised, hatched, called in, or for the training room: nobody's roster has them.
	assert_true(brood.size() <= 4, "nowhere to try %s" % [brood])


func test_the_bots_can_die_and_bring_the_thing_along() -> void:
	var runs := PLAN.runs({"kind": "enemy", "id": "marsh_wisp", "isnew": false}, 2).filter(func(r: Dictionary) -> bool: return not r.gown)
	assert_true(runs.size() >= 2 and runs.size() <= 4, "two seeds in at most two places (%d)" % runs.size())
	assert_false("--god" in runs[0].args, "a trial can be lost")
	var weapon := ""
	for id: StringName in GameContent.item_bases():
		if not GameContent.item_bases()[id].home_biomes.is_empty() and GameContent.item_bases()[id].slot == &"weapon":
			weapon = String(id)
			break
	assert_true(("--weapon=" + weapon) in PLAN.runs({"kind": "weapon", "id": weapon, "isnew": true}, 1)[0].args)
	assert_true("--promote=berserker" in PLAN.runs({"kind": "class", "id": "berserker", "isnew": true}, 1)[0].args)


func _side(kills: Dictionary, damage: Dictionary, deaths: Array = [], bars := 1.0) -> Dictionary:
	var row := {"depth": 1, "place": "x", "result": "cleared", "time": 60.0, "bars": bars, "kills": kills, "damage_by": damage, "deaths": deaths}
	return REPORT.read([{"output": "[play] %s\n[smoke] result=descended" % JSON.stringify(row), "seed": 1, "class": "monk", "name": "r"}])


func _kills(n: int, each: float) -> Dictionary:
	return {"n": n, "time": n * each, "boss": false}


func test_a_mob_is_held_up_to_its_neighbours() -> void:
	var usual := {"rat": _kills(10, 2.0), "crow": _kills(10, 2.0), "toad": _kills(10, 2.0)}
	var thing := {"kind": "enemy", "id": "wisp", "isnew": true}
	var fair := "\n".join(REPORT.lines(thing, _side(usual.merged({"wisp": _kills(10, 2.2)}), {"rat": 20, "crow": 20, "toad": 20, "wisp": 22})))
	assert_false(fair.contains("- "), "nothing to say about a fair one: %s" % fair)
	var harsh := "\n".join(REPORT.lines(thing, _side(usual.merged({"wisp": _kills(10, 6.0)}), {"rat": 20, "crow": 20, "toad": 20, "wisp": 90})))
	for word: String in ["HITS HARD", "SPONGE", "DAMAGE HOG"]:
		assert_true(harsh.contains(word), "%s: %s" % [word, harsh])
	assert_true("\n".join(REPORT.lines(thing, _side(usual, {"rat": 5}))).contains("NEVER MET"))


func test_before_and_after() -> void:
	var thing := {"kind": "map", "id": "x", "isnew": false}
	var kills := {"rat": _kills(10, 2.0)}
	assert_true("\n".join(REPORT.lines(thing, _side(kills, {"rat": 20}, [], 3.0), _side(kills, {"rat": 20}, [], 1.0))).contains("HARDER"))
	assert_true("\n".join(REPORT.lines(thing, _side(kills, {"rat": 20}, [{"by": {"rat": 9}, "last": "rat"}]), _side(kills, {"rat": 20}))).contains("DEADLIER"))
	assert_false("\n".join(REPORT.lines(thing, _side(kills, {"rat": 20}), _side(kills, {"rat": 20}))).contains("- "))


func test_things_can_be_tried_by_name() -> void:
	assert_eq(PLAN.named(PackedStringArray(["groundskeeper", "test_grounds", "nobody"])), [{"kind": "enemy", "id": "groundskeeper", "isnew": false, "asked": true},
		{"kind": "map", "id": "test_grounds", "isnew": false, "asked": true}] as Array[Dictionary])


## Matt, 2026-12-31: the groundskeepers felt overpowered to someone whose gear was still on the body.
func test_the_campaign_is_also_tried_without_gear() -> void:
	var runs := PLAN.runs({"kind": "map", "id": "test_grounds", "isnew": false}, 2)
	assert_eq(runs.filter(func(r: Dictionary) -> bool: return r.gown and "--gown" in r.args).size(), 2, "each run again without gear")
	assert_eq(runs.filter(func(r: Dictionary) -> bool: return not r.gown and not "--gown" in r.args).size(), 2)
	assert_false(PLAN.runs({"kind": "season", "id": "velocorp s1", "isnew": false}, 1).any(func(r: Dictionary) -> bool: return r.gown), "a season has no bodies to walk back to")


func test_the_walk_back_is_compared_with_having_gear() -> void:
	var thing := {"kind": "map", "id": "x", "isnew": false}
	var kills := {"rat": _kills(10, 2.0)}
	var dead := [{"by": {"rat": 9}, "last": "rat"}]
	assert_true("\n".join(REPORT.gown_lines(thing, _side(kills, {"rat": 20}), _side(kills, {"rat": 20}, dead))).contains("NO WAY BACK"))
	assert_false("\n".join(REPORT.gown_lines(thing, _side(kills, {"rat": 20}, dead), _side(kills, {"rat": 20}, dead))).contains("NO WAY BACK"), "as deadly with gear")


## The bots dodged 41 of a Groundskeeper's 49 swings, so its damage looked ordinary; the ones that landed took up to 66%.
func test_a_heavy_blow_shows_even_when_nearly_all_are_dodged() -> void:
	var usual := {"rat": _kills(10, 2.0), "crow": _kills(10, 2.0), "keeper": _kills(10, 2.0)}
	for worst: float in [0.66, 0.2]:
		var row := {"depth": 1, "place": "x", "result": "cleared", "time": 60.0, "bars": 1.0, "kills": usual, "damage_by": {"rat": 20, "crow": 20, "keeper": 20}, "deaths": [],
			"blows": {"keeper": {"thrown": 49, "landed": 0, "worst": worst, "at_once": 2}}}
		var side := REPORT.read([{"output": "[play] %s\n[smoke] result=descended" % JSON.stringify(row), "seed": 1, "class": "monk", "name": "r"}])
		assert_eq("\n".join(REPORT.lines({"kind": "enemy", "id": "keeper", "isnew": false}, side)).contains("HEAVY BLOWS"), worst > 0.5, "a blow of %.2f" % worst)
