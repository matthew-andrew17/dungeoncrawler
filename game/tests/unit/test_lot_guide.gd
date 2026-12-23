extends TestCase
## Who does what in The Lot (LotGuide): the table behind the signs, the map, the directory and the menus.


func _profile() -> Profile:
	var p := Profile.new()
	p.persist = false
	return p


func test_every_vendor_is_described() -> void:
	assert_eq(LotGuide.validate(), PackedStringArray(), "LotGuide problems")
	var signposted := {}
	for district: Dictionary in LotLayout.DISTRICTS:
		assert_true(LotGuide.DISTRICTS.has(district.name), "%s has a guide row" % district.name)
		for id: StringName in LotGuide.DISTRICTS[district.name].vendors:
			signposted[id] = true
	for id in LotGuide.DIRECTORY:
		assert_true(signposted.has(id), "%s is on a signpost" % id)
		assert_true(LotLayout.buildings().has(id), "%s has a building" % id)


func test_a_store_says_whether_it_can_open() -> void:
	var p := _profile()
	assert_eq(LotGuide.state(p, &"merch_store").kind, &"closed", "nobody to hire")
	assert_eq(LotGuide.state(p, &"accounts_payable").kind, &"open", "the temp desk serves")
	p.retirees.append({"name": "Test", "race": "human", "class": "fighter", "facility": "", "stars": 2, "org": "velocorp", "level": 5})
	assert_eq(LotGuide.state(p, &"merch_store").kind, &"hire", "someone could run it")
	assert_eq(LotGuide.state(p, &"accounts_payable").kind, &"hire")
	assert_true(p.hire(0, &"merch_store"))
	assert_eq(LotGuide.state(p, &"merch_store").kind, &"open", "staffed")
	assert_eq(LotGuide.state(p, &"craft_services").kind, &"closed", "the only retiree has a job")


func test_affordable_counts_what_you_can_buy_now() -> void:
	var p := _profile()
	assert_eq(LotGuide.affordable(p, &"accounts_payable"), 0, "broke")
	p.residuals = 50
	assert_eq(LotGuide.affordable(p, &"accounts_payable"), 1, "the Hunter, and only the Hunter, costs R50")
	assert_eq(LotGuide.affordable(p, &"craft_services"), 0, "closed stores sell nothing")
	p.retirees.append({"name": "Test", "race": "human", "class": "fighter", "facility": "craft_services", "stars": 1, "org": "velocorp", "level": 5})
	assert_eq(LotGuide.affordable(p, &"craft_services"), 2, "both potions")


func test_tier_lines_cover_everything_sold() -> void:
	for facility in MetaRules.STAFFED:
		assert_eq(LotGuide.tier_lines(facility).size(), MetaRules.MAX_TIER, "%s: a line per tier" % facility)
	var tavern := "; ".join(LotGuide.tier_lines(&"tavern"))
	for id: StringName in MetaRules.TAVERN_MENU:
		assert_true(tavern.contains(str(MetaRules.TAVERN_MENU[id].name)), "%s is on a tier line" % id)
	assert_true(LotGuide.tier_lines(&"merch_store")[1].contains("Flaming Arrows"), "arrows come at tier 2")
