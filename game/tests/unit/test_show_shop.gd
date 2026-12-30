extends TestCase
## What gold buys in a season (ShopCatalog): the workshop by floor, each show's own service, and how long a season is.


func test_season_workshop_grows_with_the_floors() -> void:
	assert_eq([1, 2, 3, 5, 7].map(func(d: int) -> int: return ShopCatalog.season_refit_cap(d)), [1, 1, 2, 3, 4])
	assert_eq(ShopCatalog.season_refit_cap(99), Item.REFIT_MAX)
	var ids := func(campaign: bool) -> Array: return ShopCatalog.workshop_rows(campaign).map(func(r: Dictionary) -> String: return r.id)
	assert_true(ids.call(true).has("belt"))
	assert_false(ids.call(false).has("belt"), "a season's Bandolier is on the Services tab")
	var build := CharacterBuild.create()
	var hub := ShopCatalog.workshop_price("satchel", build)
	var season := ShopCatalog.workshop_price("satchel", build, 1.0, false)
	assert_true(season > 0 and season < hub, "a satchel for one season is cheaper than one for good")
	build.satchels = 2
	assert_eq(ShopCatalog.workshop_price("satchel", build, 1.0, false), 0)
	for row in ShopCatalog.workshop_rows(false):
		assert_false(ShopCatalog.workshop_text(row, false).contains("for good"), "%s ends with the season" % row.id)


func test_every_show_sells_something_of_its_own() -> void:
	for org: OrgDefinition in GameContent.org_list():
		var own := ShopCatalog.ITEMS.filter(func(i: Dictionary) -> bool: return i.get("show", &"") == org.id)
		assert_eq(own.size(), 1, "%s has its own service" % org.id)
		for item: Dictionary in own:
			assert_true(ShopCatalog.stocked(item, false, false, org.id))
			assert_false(ShopCatalog.stocked(item, true, true, org.id), "the campaign isn't a show")
			assert_false(ShopCatalog.stocked(item, false, false, &"another"))


func test_expedited_filing_stamps_what_is_not_done() -> void:
	var org := GameContent.org(&"bureau")
	Contracts.start_floor(org, 5, 3)
	Contracts.current = [
		{"id": "a", "title": "Limit", "text": "", "counter": "damage", "at_most": true, "target": 10},
		{"id": "b", "title": "Goal", "text": "", "counter": "kills", "at_most": false, "target": 5}]
	assert_eq(Contracts.expedite(), "Goal", "the one that isn't met yet")
	Contracts.counters["damage"] = 50
	assert_eq(Contracts.filed(Contracts.counters), 1)
	assert_eq(Contracts.expedite(), "Limit", "a broken limit can be stamped too")
	assert_eq(Contracts.filed(Contracts.counters), 2)
	assert_eq(Contracts.expedite(), "", "nothing left to stamp")
	Contracts.start_floor(null, 0, 1)


func test_seasons_come_in_a_range_of_lengths() -> void:
	var billed: Array[int] = []
	for book in StoryBook.all():
		billed.append(book.minutes)
		var org := GameContent.org(book.org)
		assert_true(book.length_text(org).contains("%d floors" % book.floors(org)) and book.length_text(org).contains("%d minutes" % book.minutes))
		for d in range(1, book.floors(org) + 1):
			assert_true(book.words(d) > 0, "%s floor %d has something to read" % [book.season_label(), d])
	assert_eq(billed.min(), StoryBook.MINUTES_MIN, "a quick one")
	assert_true(billed.max() >= 50 and billed.max() <= StoryBook.MINUTES_MAX, "a whole evening, inside the hour")


func test_a_bigger_floor_pays_no_more_levels() -> void:
	for book in StoryBook.all():
		var enemies := book.floor_size * book.floor_size
		assert_almost(enemies * book.xp_share(), 1.0, 0.001, "%s: more enemies, the same XP" % book.season_label())
