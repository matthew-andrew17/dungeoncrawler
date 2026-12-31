extends TestCase
## Matt's lasting rules (docs/HOUSE_RULES.md), checked over the whole game rather than where the last slip was. The
## checks read folders, so what is added next is checked without anybody remembering to.

const RULES := "res://../docs/HOUSE_RULES.md"
const AI := "The System AI"
## The only places where the Dungeon has a line in a scene (STORY_GUIDE "The System AI in stories"): its voice comes in
## Act 2 of the campaign and is answered in Act 3, a little at a time. `<file under data/>: lines`.
const AI_LINES := {"campaign/floor_31.tres": 1, "campaign/pumping_station.tres": 2, "campaign/lowfield.tres": 2,
	"campaign/ashgate.tres": 2, "campaign/hall_of_records.tres": 2, "campaign/boards_tower.tres": 2}
## Scripts that name it as a speaker: the one that knows who everybody is. The tests' own scenario checks that it is silent.
const AI_SCRIPTS: Array[String] = ["systems/audience/story_book.gd", "world/scenario_runner.gd"]
## Words about the show, which no story but the one about the show may use (STORY_GUIDE "Tone").
const SHOW_WORDS := "(?i)\\b(ratings?|viewers?|audiences?|contestants?|episodes?|sponsors?|cameras?|on air|ad breaks?)\\b"
const META_STORY := "velocorp season 1"
## Keys that hold ids or labels, not words anybody reads as story.
const NOT_WORDS: Array[String] = ["look", "sprite", "icon", "outfit", "id", "set", "kind", "at", "title"]
## Characters who talk in pieces on purpose (STORY_GUIDE "Exceptions are characters").
const CLIPPED: Array[String] = ["The Ossuary Curator", "The Dock Master", "Dock Master", "The Great File", "The Regional Manager", "Regional Manager"]


func test_every_rule_names_a_check_that_exists() -> void:
	var text := FileAccess.get_file_as_string(RULES)
	assert_true(text != "", "docs/HOUSE_RULES.md is there")
	var scenarios := FileAccess.get_file_as_string("res://tools/dev.gd")
	var rows := 0
	for line in text.split("\n"):
		if not line.begins_with("| ") or line.begins_with("| Rule") or line.begins_with("|-"):
			continue
		rows += 1
		var cells := line.trim_prefix("|").trim_suffix("|").split("|")
		assert_eq(cells.size(), 3, "rule, since when, check: %s" % line)
		if cells.size() != 3:
			continue
		var named := 0
		for found in _all("`([a-z_]+)::(test_[a-z0-9_]+)`", cells[2]):
			named += 1
			var script := FileAccess.get_file_as_string("res://tests/unit/%s.gd" % found.get_string(1))
			assert_true(script.contains("func %s(" % found.get_string(2)), "%s is still a test" % found.get_string())
		for found in _all("`scenario ([a-z_]+)`", cells[2]):
			named += 1
			assert_true(scenarios.contains("\t\"%s\": [[" % found.get_string(1)), "%s is still a scenario" % found.get_string())
		assert_true(named > 0 or cells[2].contains("By eye"), "a check, or an honest 'By eye': %s" % cells[0].strip_edges())
	assert_true(rows >= 20, "%d rules" % rows)


func test_the_system_ai_speaks_only_where_the_story_has_it_speak() -> void:
	var said := {}
	for path in _files("res://data", ["json", "tres"]):
		var lines := _all("\"?speaker\"?\\s*:\\s*&?\"%s\"" % AI, FileAccess.get_file_as_string(path)).size()
		if lines > 0:
			said[path.trim_prefix("res://data/")] = lines
	assert_eq(said, AI_LINES, "lines from the System AI in scenes")
	for path in _files("res://", ["gd"]):
		var id := path.trim_prefix("res://")
		if id.begins_with("tests/") or id in AI_SCRIPTS:
			continue
		var code := _code(path)
		# Its name on its own is a speaker; inside a longer text it is a sign, a window or somebody talking about it.
		assert_false(code.contains("\"%s\"" % AI) or code.contains("SYSTEM_AI"), "%s gives the System AI a line in a scene" % id)


func test_stories_dont_talk_about_the_show() -> void:
	var words := RegEx.create_from_string(SHOW_WORDS)
	for said in _story_texts():
		if said.where == META_STORY or str(said.key) in NOT_WORDS:
			continue
		var found := words.search(str(said.text))
		assert_true(found == null, "%s says '%s': %s" % [said.where, found.get_string() if found else "", said.text])


func test_people_talk_in_whole_sentences() -> void:
	# "Grave occupancy: zero." is a form; "Cold. Dark. Quiet." is a machine being moody. Matt, 2026-12-30.
	var form := RegEx.create_from_string("(?i)^[^:.]{2,40}: (zero|none|nil|nothing|pending|unknown|yes|no|immaculate)\\.")
	var pieces := RegEx.create_from_string("(?:^|[.!?] )(?:[A-Z][\\w']*(?: [\\w']+)?[.!?](?: |$)){3}")
	for said in _story_texts():
		if said.key != "text" or said.speaker == "" or str(said.speaker) in CLIPPED:
			continue
		assert_true(form.search(str(said.text)) == null, "%s, %s fills in a form: %s" % [said.where, said.speaker, said.text])
		assert_true(pieces.search(str(said.text)) == null, "%s, %s talks in pieces: %s" % [said.where, said.speaker, said.text])


## Matt, 2026-12-29: ranged attacks still painted their red warnings with the setting off. A mob or a shot that draws its
## wind-up has to ask. Boss signatures don't: the picture on the floor is the attack.
func test_painted_warnings_can_be_switched_off() -> void:
	for folder: String in ["res://entities/enemies", "res://entities/projectiles"]:
		for path in _files(folder, ["gd"]):
			var code := _code(path)
			if path.contains("/signatures/") or not code.contains("AI.TELEGRAPH") or not code.contains("func _draw"):
				continue
			assert_true(code.contains("Settings.show_telegraphs()"), "%s draws its wind-up and never asks Settings.show_telegraphs()" % path)


## GitHub names its suites one by one, and until 2026-12-18 it skipped half of them.
func test_github_runs_every_suite() -> void:
	var ci := FileAccess.get_file_as_string("res://../.github/workflows/ci.yml")
	var dev := FileAccess.get_file_as_string("res://tools/dev.gd")
	for kind: String in ["smoke", "scenario"]:
		var table := dev.get_slice("const %s_SUITES := {" % kind.to_upper(), 1).get_slice("\n}", 0)
		var run := {}
		for found in _all("command: %s ([^\\n]*)" % kind, ci):
			for word in found.get_string(1).strip_edges().split(" "):
				run[word] = true
		var suites := _all("(?m)^\\t\"([a-z0-9_]+)\": \\[", table)
		assert_true(suites.size() >= 9, "%s suites found" % kind)
		for suite in suites:
			assert_true(run.has(suite.get_string(1)), "GitHub never runs `%s %s` (.github/workflows/ci.yml)" % [kind, suite.get_string(1)])


# --- reading ---

func _all(pattern: String, text: String) -> Array[RegExMatch]:
	return RegEx.create_from_string(pattern).search_all(text)


func _files(folder: String, kinds: Array[String]) -> Array[String]:
	var out: Array[String] = []
	for file in DirAccess.get_files_at(folder):
		if file.get_extension() in kinds:
			out.append(folder.path_join(file))
	for below in DirAccess.get_directories_at(folder):
		if not below.begins_with("."):
			out.append_array(_files(folder.path_join(below), kinds))
	return out


## A script without its comments.
func _code(path: String) -> String:
	var out := PackedStringArray()
	for line in FileAccess.get_file_as_string(path).split("\n"):
		if not line.strip_edges().begins_with("#"):
			out.append(line)
	return "\n".join(out)


## Everything written for a story: [{where, key, speaker, text}], seasons, campaign maps and tickets.
func _story_texts() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for path in _files("res://data/stories", ["json"]):
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		for season: Dictionary in data.seasons:
			_gather(season, "%s season %d" % [path.get_file().get_basename(), int(season.season)], "", "", out)
	for path in _files("res://data/campaign", ["tres"]):
		var m := load(path) as CampaignMap
		if m:
			_gather([m.intro, m.steps, m.npc, m.folk, m.outros, m.recordings, m.journal, m.journal_done], path.get_file().get_basename(), "", "", out)
	_gather(JSON.parse_string(FileAccess.get_file_as_string("res://data/campaign/quests.json")), "tickets", "", "", out)
	assert_true(out.size() > 1000, "%d texts read" % out.size())
	return out


func _gather(of: Variant, where: String, key: String, speaker: String, out: Array[Dictionary]) -> void:
	if of is Dictionary:
		var who := str((of as Dictionary).get("speaker", speaker))
		for k: Variant in of:
			_gather(of[k], where, str(k), who, out)
	elif of is Array:
		for each: Variant in of:
			_gather(each, where, key, speaker, out)
	elif of is String or of is StringName:
		out.append({"where": where, "key": key, "speaker": speaker, "text": str(of)})
	elif of is Resource:
		for p in (of as Resource).get_property_list():
			if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
				_gather((of as Resource).get(p.name), where, str(p.name), speaker, out)
