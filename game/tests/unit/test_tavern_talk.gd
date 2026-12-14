extends TestCase
## The barman's TALK topics (TavernTalk): rumours about the next season and lounge gossip.


func _fits(lines: Array[Dictionary], what: String) -> void:
	assert_true(lines.size() >= 2 and lines.size() <= StoryBook.DIALOGUE_MAX_LINES, "%s: 2-5 lines (%d)" % [what, lines.size()])
	for l in lines:
		assert_true(str(l.text).length() <= StoryBook.DIALOGUE_MAX_CHARS, "%s: a line fits the bubble" % what)
		assert_true(str(l.speaker) != "", "%s: every line has a speaker" % what)


func test_rumours_come_from_every_written_season() -> void:
	for org: StringName in [&"velocorp", &"gravemark", &"bureau"]:
		for season in StoryBook.season_count(org):
			var book := StoryBook.load_for(org, season + 1)
			var lines := TavernTalk.rumour_lines("Bram", {"title": book.title, "blurb": book.blurb, "objective": book.objective(1), "rerun": 0})
			_fits(lines, "%s season %d" % [org, season + 1])
			assert_true(str(lines[0].text).contains(book.title), "the rumour names the season")
			assert_eq(lines.filter(func(l: Dictionary) -> bool: return l.speaker == TavernTalk.SYSTEM).size(), 1, "the System AI butts in once")


func test_rumours_without_a_story_and_for_reruns() -> void:
	_fits(TavernTalk.rumour_lines("Bram", {}), "no story")
	var again := TavernTalk.rumour_lines("Bram", {"title": "T", "rerun": 2})
	assert_true(str(again[0].text).contains("again"), "a rerun is flagged")


func test_gossip_uses_retiree_names() -> void:
	var regulars := [{"name": "Ada", "bark": "Fine."}, {"name": "Cy", "bark": "Hm."}]
	var staff := [{"name": "Dot", "post": "Merch Store"}]
	var lines := TavernTalk.gossip_lines("Bram", regulars, staff, 0)
	_fits(lines, "gossip")
	var speakers := lines.map(func(l: Dictionary) -> String: return l.speaker)
	assert_true(speakers.has("Ada"), "a regular speaks for themselves")
	assert_true(lines.any(func(l: Dictionary) -> bool: return str(l.text).contains("Dot")), "staff get a mention")
	assert_eq(TavernTalk.gossip_lines("Bram", regulars, staff, 1)[0].text == lines[0].text, false, "pick rotates who is talked about")


func test_gossip_with_nobody_about() -> void:
	_fits(TavernTalk.gossip_lines("Bram", [], [], 0), "empty lounge")
	_fits(TavernTalk.gossip_lines("Bram", [], [{"name": "Dot", "post": "Craft Services"}], 0), "only staff")
