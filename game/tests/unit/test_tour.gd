extends TestCase
## The bot tour (TourPlan, TourReport) and the roll call (RollCall): new content is tested because it exists.

const PLAN := preload("res://systems/progress/tour_plan.gd")
const REPORT := preload("res://systems/progress/tour_report.gd")
const ROLL := preload("res://systems/progress/roll_call.gd")

const GAPS_LEFT := 15


func _run(result: String, slowest: float = 5.0, at: float = 10.0, yardstick: float = 0.68) -> String:
	return "[frames] %s\n[smoke] result=%s time=1.0s" % [JSON.stringify({"place": "x", "slowest": slowest, "slowest_at": at, "yardstick": yardstick}), result]


func test_the_tour_goes_everywhere() -> void:
	var names := PLAN.stops().map(func(s: Dictionary) -> String: return str(s.name))
	for org: OrgDefinition in GameContent.org_list():
		for season in range(1, StoryBook.season_count(org.id) + 1):
			for depth in range(1, StoryBook.load_for(org.id, season).floors(org) + 1):
				assert_true("%s s%d floor %d" % [org.id, season, depth] in names, "%s season %d floor %d is on the tour" % [org.id, season, depth])
	for file in DirAccess.get_files_at("res://data/campaign"):
		if file.ends_with(".tres"):
			var id := file.get_basename()
			assert_eq(id in names, not CampaignState.HUBS.has(StringName(id)), "%s: every map but the hubs" % id)
	var once := {}
	for named: String in names:
		once[named] = true
	assert_eq(once.size(), names.size(), "no name twice")


func test_machines_share_the_tour_without_gaps() -> void:
	var all := PLAN.stops()
	var seen := {}
	for part in [1, 2, 3]:
		for stop in PLAN.share(all, part, 3):
			assert_false(seen.has(stop.name), "%s is played once" % stop.name)
			seen[stop.name] = true
	assert_eq(seen.size(), all.size())


func test_a_stop_fails_on_errors_and_unfinished_floors() -> void:
	var none := PackedStringArray()
	assert_eq(REPORT.problem(_run("descended"), none), "")
	assert_eq(REPORT.problem(_run("victory"), none), "")
	assert_true(REPORT.problem(_run("stuck"), none).contains("stuck"))
	assert_true(REPORT.problem("nothing", none).contains("without a result"))
	assert_true(REPORT.problem(_run("descended"), PackedStringArray(["SCRIPT ERROR: x"])).contains("SCRIPT ERROR"))


func test_a_freeze_counts_when_it_comes_back() -> void:
	assert_true(REPORT.freeze(_run("descended", 120.0)).is_empty(), "a short one is only worth a look")
	var first := REPORT.freeze(_run("descended", 600.0, 70.0))
	assert_almost(first.ms, 600.0)
	assert_true(REPORT.is_real(first, REPORT.freeze(_run("descended", 480.0, 70.4))), "the same moment twice is the game")
	assert_false(REPORT.is_real(first, REPORT.freeze(_run("descended", 480.0, 20.0))), "another moment is the machine")
	assert_false(REPORT.is_real(first, REPORT.freeze(_run("descended", 20.0, 70.0))))
	assert_true(REPORT.freeze(_run("descended", 400.0, 1.0, 1.36)).is_empty(), "the limit grows on a machine half as fast")


func test_the_roll_call_names_what_nobody_met() -> void:
	var out := "[met] %s\n[met] %s" % [
		JSON.stringify({"stop": "vat_room", "staged": false, "enemies": ["rat"], "skills": ["slash"], "weapons": [], "steps": ["key"]}),
		JSON.stringify({"stop": "", "staged": true, "enemies": ["ghost"], "skills": ["hymn"], "weapons": ["mop"], "steps": ["door"]})]
	var seen := ROLL.met(out)
	assert_eq(seen.places.keys(), ["vat_room"])
	assert_eq(seen.enemies.keys(), ["rat"], "a scenario's stand-in isn't met in play")
	assert_eq(seen.skills.keys(), ["slash", "hymn"], "but an attack tried in one is tried")
	assert_eq(seen.steps.keys(), ["vat_room: key"])
	var all := {"places": {"vat_room": true}, "enemies": {"rat": true, "ghost": true, "bat": true, "owl": true}, "skills": {"slash": true, "hymn": true},
		"weapons": {}, "steps": {}}
	var book := {"known": {"places": ["vat_room"], "enemies": ["bat", "dodo"]}, "gaps": {"enemies": ["owl"], "skills": ["slash"]}}
	var found := ROLL.compare(all, seen, book)
	assert_eq(found.missing, PackedStringArray(["enemies: ghost"]), "new, and nobody met it")
	assert_eq(found.stale, PackedStringArray(["enemies: dodo"]))
	assert_eq(found.quiet, PackedStringArray(["enemies: bat"]), "met once before: not a failure")
	assert_eq(found.new, PackedStringArray(["enemies: rat", "skills: hymn"]))
	assert_eq(found.closed, PackedStringArray(["skills: slash"]))
	var after := ROLL.updated(all, seen, book)
	assert_eq(after.known.enemies, ["bat", "rat"])
	assert_eq(after.gaps.enemies, ["owl"])
	assert_eq(ROLL.compare(all, seen, after).missing, PackedStringArray(["enemies: ghost"]), "writing the book hides nothing")


## Reaching one of these takes it off the list; nothing new goes on it.
func test_the_known_gaps_only_shrink() -> void:
	var book := ROLL.book()
	var total := 0
	for kind: String in book.gaps:
		total += (book.gaps[kind] as Array).size()
	assert_true(total <= GAPS_LEFT, "%d gaps, %d allowed" % [total, GAPS_LEFT])
	assert_eq(ROLL.compare(ROLL.expected(), ROLL.met(""), book).stale, PackedStringArray(), "everything in the book still exists")
