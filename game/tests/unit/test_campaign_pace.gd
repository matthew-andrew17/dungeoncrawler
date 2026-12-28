extends TestCase
## The campaign's slower climb and its gold sinks (playtest 2026-12-28): CampaignPace, SkillGate, and the
## workshop, refits and shelves of the hub shops (ShopCatalog, Item.refit, CampaignState.shelf).

const CURVE: LevelCurve = preload("res://data/progression/contestant_curve.tres")
const BAND := Vector2i(2, 4)


func _in_campaign(body: Callable) -> void:
	var before := CampaignState.current
	CampaignState.current = CampaignState.create(7, GameContent.org(CampaignState.RULES_ORG))
	body.call(CampaignState.current)
	CampaignState.current = before


func _at_level(klass: StringName, level: int) -> CharacterBuild:
	var build := CharacterBuild.create()
	build.set_class(klass)
	build.on_level(level)
	return build


func test_xp_fades_at_the_top_of_a_maps_band() -> void:
	assert_almost(CampaignPace.share(3, BAND), 1.0)
	assert_almost(CampaignPace.share(4, BAND), CampaignPace.AT_TOP)
	assert_almost(CampaignPace.share(5, BAND), CampaignPace.ONE_ABOVE)
	assert_almost(CampaignPace.share(9, BAND), CampaignPace.BEYOND)
	assert_almost(CampaignPace.share(9, CampaignPace.NO_BAND), 1.0, 0.0001, "seasons and hubs count it all")
	assert_eq(CampaignPace.band_of(CampaignState.map(CampaignState.HUB)), CampaignPace.NO_BAND)
	assert_eq(CampaignPace.band_of(null), CampaignPace.NO_BAND)


func test_one_big_reward_cant_jump_the_fade() -> void:
	var big := Experience.new(CURVE)
	var lump := CampaignPace.worth(big, 3000.0, BAND)
	var small := Experience.new(CURVE)
	var carry := 0.0
	for i in 3000:
		carry += CampaignPace.worth(small, 1.0, BAND)
		var whole := floori(carry)
		small.add(whole)
		carry -= whole
	big.add(floori(lump))
	assert_eq(big.level, small.level, "paid at once or one point at a time, it buys the same level")
	assert_true(big.level <= BAND.y + 2, "and not one far past the map (%d)" % big.level)
	assert_almost(CampaignPace.worth(Experience.new(CURVE), 3000.0, CampaignPace.NO_BAND), 3000.0)


func test_class_skills_open_one_after_another_up_the_tree() -> void:
	for c: ClassDefinition in GameContent.selectable_classes():
		var build := CharacterBuild.create()
		build.set_class(c.id)
		assert_true(SkillGate.LADDERS.has(c.skill_pool.size()), "%s: a ladder for %d skills" % [c.id, c.skill_pool.size()])
		_check_ladder(build, c.skill_pool)
		for sub in Promotion.subclasses_of(c.id):
			var promoted := CharacterBuild.create()
			promoted.set_class(c.id)
			promoted.promote(sub.id)
			assert_true(SkillGate.SUBCLASS_LADDERS.has(sub.skill_pool.size()), "%s: a ladder for %d skills" % [sub.id, sub.skill_pool.size()])
			assert_true(SkillGate.level_for(promoted, sub.starting_skill) <= SkillGate.PROMOTION_LEVEL, "%s: taught on promotion" % sub.id)
			_check_ladder(promoted, sub.skill_pool)
	for id in GameContent.generic_skills():
		assert_true(SkillGate.GENERIC.has(id), "general skill %s has a level" % id)


func _check_ladder(build: CharacterBuild, pool: Array) -> void:
	var last := 0
	for id: StringName in pool:
		var level := SkillGate.level_for(build, id)
		assert_true(level > last, "%s opens after the skill before it (%d)" % [id, level])
		last = level
		var parent := GameContent.skill(id).requires
		if parent != &"" and id != build.class_def().starting_skill:
			assert_true(SkillGate.level_for(build, parent) < level, "%s opens after %s" % [id, parent])
		# Attribute points spent on it alone would always be enough by then, for any species.
		var points := SkillGate.attribute_for(build, id)
		assert_true(points <= 7 + (level - 1) * CharacterBuild.STAT_POINTS_PER_LEVEL, "%s asks for %d at level %d" % [id, points, level])


func test_gates_stand_in_the_campaign_only() -> void:
	var build := _at_level(&"fighter", 2)
	assert_true(build.knows(&"cleave"), "a season teaches the first skill at the first level-up")
	assert_true(build.learnable_skills().has(&"dramatic_entrance"))
	_in_campaign(func(_c: CampaignState) -> void:
		var slow := _at_level(&"fighter", 2)
		assert_false(slow.knows(&"cleave"), "the campaign's comes at level 3")
		slow.on_level(3)
		assert_true(slow.knows(&"cleave"))
		slow.on_level(6)
		assert_false(slow.learnable_skills().has(&"dramatic_entrance"), "level 6 isn't enough on its own")
		assert_true(SkillGate.next_text(slow).contains("Might"), SkillGate.next_text(slow))
		slow.train(&"might", SkillGate.attribute_for(slow, &"dramatic_entrance") - slow.base_attribute(&"might"))
		assert_true(slow.learnable_skills().has(&"dramatic_entrance"), "with the Might it opens")
		assert_false(slow.learnable_skills().has(&"war_cry"), "the next waits for its own level")
		assert_false(SkillGate.allows_rank(slow, &"cleave", 3), "ranks open two levels apart")
		assert_true(SkillGate.allows_rank(slow, &"cleave", 2))
		assert_true(build.knows(&"cleave"), "known skills are never taken away"))


func test_a_low_level_campaign_hand_still_has_cards() -> void:
	_in_campaign(func(_c: CampaignState) -> void:
		for c: ClassDefinition in GameContent.selectable_classes():
			for level in range(2, 15):
				var build := _at_level(c.id, level)
				var rng := RandomNumberGenerator.new()
				rng.seed = level
				var hand := LevelUpOffers.deal(build, rng)
				assert_true(hand.size() > LevelUpOffers.UPGRADE_CARDS, "%s level %d: a skills row and an upgrades row" % [c.id, level]))


func test_workshop_prices_run_out() -> void:
	var build := CharacterBuild.create()
	for id: String in ["satchel", "belt"]:
		var prices: Array = ShopCatalog.workshop_item(id).prices
		assert_eq(ShopCatalog.workshop_price(id, build), int(prices[0]))
	build.satchels = 2
	assert_eq(ShopCatalog.workshop_price("satchel", build), 0, "no third satchel")
	assert_eq(build.bag_size(), CharacterBuild.BAG_SIZE + 2 * CharacterBuild.SATCHEL_SLOTS)
	build.belts = 1
	assert_eq(ShopCatalog.limit(ShopCatalog.find("potion"), build), int(ShopCatalog.find("potion").max) + 1)
	assert_eq(ShopCatalog.limit(ShopCatalog.find("reroll"), build), int(ShopCatalog.find("reroll").max), "a belt holds potions only")
	assert_eq(ShopCatalog.workshop_price("retrain", build), 0, "nothing spent, nothing to give back")
	build.train(&"might", 3)
	build.train(&"agility", 2)
	assert_true(ShopCatalog.workshop_price("retrain", build) > 0)
	assert_eq(build.untrain(), 5)
	assert_eq(build.stat_points, 5)
	var back := CharacterBuild.from_dict(build.to_dict())
	assert_eq([back.satchels, back.belts], [2, 1], "upgrades are saved")


func test_a_refit_improves_the_good_and_saves() -> void:
	var item := Item.new()
	item.name = "Test Ring"
	item.slot = &"ring"
	item.mods = PackedStringArray(["might +10", "move_speed -10%"])
	var plain := ShopCatalog.refit_price(item)
	item.refit = 2
	assert_almost(item.modifiers(&"")[0].value, 12.0)
	assert_almost(item.modifiers(&"")[1].value, -0.1, 0.0001, "a drawback gets no worse")
	assert_eq(item.title(), "Test Ring +2")
	assert_eq(item.describe_lines()[0], "+12 Might")
	assert_eq(ShopCatalog.refit_price(item), plain * 3, "each refit costs more than the last")
	assert_eq(Item.from_dict(item.to_dict()).refit, 2)
	item.slot = &"weapon"
	assert_eq(item.modifiers(&"").size(), 3, "a refitted weapon also hits harder")
	assert_eq(ShopCatalog.refit_cap(0), ShopCatalog.REFIT_FIRST_HUB)
	assert_eq(ShopCatalog.refit_cap(9), Item.REFIT_MAX)


func test_hub_shelves_follow_the_road() -> void:
	var c := CampaignState.create(7, GameContent.org(CampaignState.RULES_ORG))
	c.travel(CampaignState.HUB)
	var start := c.progress_depth()
	c.shelf().sold.append(3)
	assert_eq(c.shelf().sold, [3], "what was bought stays bought")
	var back := CampaignState.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	assert_eq(back.shelf().sold.size(), 1, "across a quit too")
	c.travel(&"deep_wychwood")
	c.clear_map(&"deep_wychwood")
	c.travel(CampaignState.HUB)
	assert_true(c.shelf().sold.is_empty(), "a trip refills it")
	assert_true(c.progress_depth() > start, "with better stock")
	assert_true(ShopCatalog.restock_price(3, 1) == 2 * ShopCatalog.restock_price(3, 0), "paid restocks double")
	var rng := RandomNumberGenerator.new()
	for i in 20:
		rng.seed = i
		var show := ShopCatalog.roll_showcase(rng, ShopCatalog.SHOWCASE_EPIC_DEPTH, GameContent.item_bases().values(), GameContent.affixes().values(), [])
		assert_eq(show.size(), ShopCatalog.SHOWCASE)
		assert_true(show[0].rarity >= Item.Rarity.EPIC and show[1].rarity >= Item.Rarity.RARE)
