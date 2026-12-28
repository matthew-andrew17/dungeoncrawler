extends TestCase
## Subclass promotions (docs/CLASS_CONCEPTS.md): the offer floor, the class swap, the pool merge, saves,
## the validator and every shipped subclass.

const BASES: Array[StringName] = [&"fighter", &"hunter", &"pyromancer", &"bard", &"rogue", &"monk"]


func _build(base: StringName) -> CharacterBuild:
	var build := CharacterBuild.create()
	build.set_class(base)
	return build


func test_offer_floor_is_the_first_stairs_past_the_midpoint() -> void:
	assert_eq(Promotion.offer_floor(5), 3, "5 floors: after floor 3")
	assert_eq(Promotion.offer_floor(8), 4, "8 floors: after floor 4")
	assert_eq(Promotion.offer_floor(2), 1)
	assert_eq(Promotion.offer_floor(1), 1)
	assert_eq(Promotion.offer_floor(6), 3)


func test_due_needs_a_class_the_floor_and_no_earlier_answer() -> void:
	var build := _build(&"fighter")
	assert_false(Promotion.due(build, 2, 5), "too early")
	assert_true(Promotion.due(build, 3, 5), "after floor 3 of 5")
	assert_true(Promotion.due(build, 4, 5), "a floor late (an old save) still offers it")
	assert_false(Promotion.due(build, 5, 5), "never on the finale's floor")
	assert_false(Promotion.due(CharacterBuild.create(), 3, 5), "no class yet")
	build.promotion_declined = true
	assert_false(Promotion.due(build, 3, 5), "declined is final")
	var other := _build(&"hunter")
	assert_true(Promotion.choose(other, 0))
	assert_false(Promotion.due(other, 3, 5), "already promoted")


func test_campaign_offers_once_the_road_is_deep_enough() -> void:
	var build := _build(&"fighter")
	assert_false(Promotion.due_in_campaign(build, Promotion.CAMPAIGN_DEPTH - 1), "not in the Prologue or the Grounds")
	assert_false(Promotion.due_in_campaign(build, Promotion.CAMPAIGN_DEPTH), "nor below the promotion level")
	build.on_level(SkillGate.PROMOTION_LEVEL)
	assert_true(Promotion.due_in_campaign(build, Promotion.CAMPAIGN_DEPTH))
	assert_false(Promotion.due_in_campaign(CharacterBuild.create(), 5), "no class yet")
	assert_true(Promotion.choose(build, 3), "stay")
	assert_false(Promotion.due_in_campaign(build, 5), "declined is final")


func test_every_base_has_three_subclasses() -> void:
	for base in BASES:
		assert_eq(Promotion.subclasses_of(base).size(), 3, "%s has three subclasses" % base)
		assert_eq(Promotion.cards(_build(base)).size(), 4, "%s: three cards plus Stay" % base)


func test_every_selectable_base_is_covered_and_has_exactly_three() -> void:
	var seen: Array[StringName] = []
	for c in GameContent.selectable_classes():
		seen.append((c as ClassDefinition).id)
		assert_eq(Promotion.subclasses_of((c as ClassDefinition).id).size(), 3, "%s has exactly three subclasses" % (c as ClassDefinition).id)
	for base in BASES:
		assert_true(seen.has(base), "%s is a selectable base" % base)
	assert_eq(seen.size(), BASES.size(), "the base list in this test is the whole Casting Call")


func test_a_base_without_subclasses_is_skipped_safely() -> void:
	var build := CharacterBuild.create()
	build.set_class(&"contestant")
	assert_true(Promotion.subclasses_of(&"contestant").is_empty())
	assert_false(Promotion.due(build, 3, 5), "no subclasses: never due")
	assert_eq(Promotion.bot_choice(build), -1, "a bot signs nothing")
	assert_false(build.promote(&"duelist"))


func test_every_subclass_skill_hangs_off_its_own_or_the_bases_tree() -> void:
	for base in BASES:
		var base_pool := _build(base).skill_pool()
		for sub in Promotion.subclasses_of(base):
			var own: Array = sub.skill_pool
			for id in own:
				var req := GameContent.skill(id).requires
				assert_true(req == &"" or own.has(req) or base_pool.has(req), "%s: %s requires %s" % [sub.id, id, req])


func test_promotion_swaps_the_class_and_keeps_the_build() -> void:
	var build := _build(&"fighter")
	build.learn(&"cleave")
	build.rank_up(&"cleave")
	build.basic_rank = 3
	build.dodge_rank = 2
	build.learn(&"war_cry")
	var weapon := build.equipped(&"weapon")
	var slots := build.slots.duplicate()
	assert_true(build.promote(&"berserker"))
	assert_eq(build.klass, &"berserker")
	assert_eq(build.promoted_from, &"fighter")
	assert_eq(build.base_class_id(), &"fighter")
	assert_true(build.is_promoted())
	assert_eq(build.class_def().display_name, "Berserker")
	assert_eq(build.rank(&"cleave"), 2, "ranks kept")
	assert_eq([build.basic_rank, build.dodge_rank], [3, 2])
	assert_true(build.knows(&"war_cry"))
	assert_true(build.equipped(&"weapon") == weapon, "equipment kept")
	for i in slots.size():
		if slots[i] != &"":
			assert_eq(build.slots[i], slots[i], "slotted skills stay put")
	assert_true(build.knows(&"bloodletting"), "the subclass's first skill comes with the paperwork")
	assert_eq(build.class_title(), "Berserker (promoted from Fighter)")
	assert_eq(build.basic_attack(), &"reaving_swing", "the Berserker swings its own signature")
	assert_false(build.promote(&"duelist"), "only one promotion")


func test_every_subclass_of_every_base_promotes_and_learns_its_start() -> void:
	for base in BASES:
		for sub in Promotion.subclasses_of(base):
			var build := _build(base)
			assert_true(build.promote(sub.id), "%s promotes" % sub.id)
			assert_true(build.knows(sub.starting_skill), "%s starts on %s" % [sub.id, sub.starting_skill])
			assert_eq(build.base_class_id(), base)
			# Every subclass has its own attack and dodge (playtest 2026-12-19: distinct playstyles).
			assert_true(build.basic_attack() != _build(base).basic_attack(), "%s has its own attack" % sub.id)
			assert_true(GameContent.skill(build.basic_attack()).basic, "%s's attack is a weapon attack" % sub.id)
			assert_true(build.dodge_skill() != _build(base).dodge_skill(), "%s has its own dodge" % sub.id)
			assert_true(GameContent.skill(build.dodge_skill()).is_movement(), "%s's dodge is a movement skill" % sub.id)
			var stats := StatBlock.new(CharacterDefinition.new().to_stats())
			build.apply_to(stats, 5)


func test_promote_rejects_the_wrong_class() -> void:
	var build := _build(&"hunter")
	assert_false(build.promote(&"berserker"), "another base's subclass")
	assert_false(build.promote(&"hunter"), "a base isn't a subclass")
	assert_false(build.promote(&"nonsense"))
	assert_false(CharacterBuild.create().promote(&"sniper"), "unclassed")
	assert_eq(build.klass, &"hunter")


func test_the_pool_merges_and_offers_subclass_skills() -> void:
	var build := _build(&"pyromancer")
	build.promote(&"geomancer")
	var pool := build.skill_pool()
	for s in [&"arcane_orb", &"repulse", &"arcane_ward", &"stone_spikes", &"quake"]:
		assert_true(pool.has(s), "pool has %s" % s)
	assert_false(pool.has(&"fireball"), "fire is the Pyromancer's school, not the Geomancer's")
	build.skills[&"stone_spikes"] = 1
	assert_true(build.learnable_skills().has(&"quake"), "the next subclass skill is learnable")
	assert_true(build.learnable_skills().has(&"arcane_orb") or build.knows(&"arcane_orb"))
	var offer_ids := []
	for c: Dictionary in LevelUpOffers.candidates(build):
		offer_ids.append(str(c.id))
	assert_true(offer_ids.has("quake"), "level-up cards can deal subclass skills")
	var other := _build(&"pyromancer")
	assert_false(other.skill_pool().has(&"quake"), "an unpromoted mage has no Quake")


func test_modifiers_add_to_the_bases_and_growth_replaces_it() -> void:
	var base := _build(&"fighter")
	var stats := StatBlock.new(CharacterDefinition.new().to_stats())
	base.apply_to(stats, 5)
	var armor_before := stats.get_value(StatBlock.ARMOR)
	var damage_before := stats.get_value(StatBlock.DAMAGE)
	base.promote(&"berserker")
	base.apply_to(stats, 5)
	assert_almost(stats.get_value(StatBlock.ARMOR), armor_before - 3.0, 0.01, "the Fighter's +3 armor stays, the downside subtracts 3")
	assert_true(stats.get_value(StatBlock.DAMAGE) > damage_before, "the bonus applies")
	var mage := _build(&"pyromancer")
	mage.promote(&"necromancer")
	mage.apply_to(stats, 5)
	assert_true(stats.get_value(StatBlock.MANA_ON_KILL) > 0.0, "mana_on_kill is a real stat now")


func test_save_round_trip_keeps_the_promotion() -> void:
	var build := _build(&"hunter")
	build.promote(&"poacher")
	var json := JSON.stringify(build.to_dict())
	var loaded := CharacterBuild.from_dict(JSON.parse_string(json))
	assert_eq(loaded.klass, &"poacher")
	assert_eq(loaded.promoted_from, &"hunter")
	assert_true(loaded.knows(&"venom_vial"))
	assert_eq(loaded.class_title(), "Poacher (promoted from Hunter)")
	var declined := _build(&"fighter")
	assert_true(Promotion.choose(declined, 3), "the last card declines")
	assert_true(declined.promotion_declined)
	assert_false(declined.is_promoted())
	var again := CharacterBuild.from_dict(JSON.parse_string(JSON.stringify(declined.to_dict())))
	assert_true(again.promotion_declined, "declining is saved")


func test_old_saves_without_promotion_fields_load() -> void:
	var d := _build(&"fighter").to_dict()
	d.erase("promoted_from")
	d.erase("promotion_declined")
	var loaded := CharacterBuild.from_dict(d)
	assert_eq(loaded.klass, &"fighter")
	assert_false(loaded.is_promoted())
	# A save with a subclass and no promoted_from field (hand-edited): the base is looked up.
	var sub := _build(&"fighter")
	sub.promote(&"duelist")
	var s := sub.to_dict()
	s.erase("promoted_from")
	assert_eq(CharacterBuild.from_dict(s).promoted_from, &"fighter")


func test_retirement_counts_a_promotion() -> void:
	var org := GameContent.org(&"velocorp")
	assert_eq(MetaRules.retirement_stars(org, 1, true), MetaRules.retirement_stars(org, 1, false) + 1)


func test_guild_halls_serve_the_base_class() -> void:
	var build := _build(&"hunter")
	build.promote(&"sniper")
	assert_eq(build.base_def().id, &"hunter")
	assert_true(build.base_def().guild_name != "")


func test_the_skill_tree_hangs_subclass_skills_under_their_base() -> void:
	var found := false
	for group: Dictionary in SkillTree.groups():
		assert_false(GameContent.classes().has(group.id) and (GameContent.classes()[group.id] as ClassDefinition).is_subclass(),
			"%s: a subclass has no tree of its own" % group.id)
		if group.id == &"fighter":
			for row: Dictionary in group.rows:
				if row.id == &"bloodletting":
					found = true
					assert_true(int(row.depth) >= 1, "Bloodletting hangs under Cleave")
					assert_true(str(row.note).contains("Berserker"))
	assert_true(found, "the Fighter's tree lists Berserker's skills")


func test_the_validator_catches_a_bad_subclass() -> void:
	var skills := GameContent.skills()
	var bases := GameContent.item_bases()
	var classes := GameContent.classes()
	var bad := ClassDefinition.new()
	bad.id = &"bad_sub"
	bad.display_name = "Bad"
	bad.description = "x"
	bad.role_text = "x"
	bad.promotes_from = &"nowhere"
	bad.selectable = true
	bad.weapon_families = [&"bow"]
	bad.dodge_skill = &"dodge_roll"
	bad.starting_weapon = &"hobby_bow"
	bad.intellect_growth = 0.5
	bad.modifiers = PackedStringArray(["bogus +1"])
	var text := " | ".join(bad.validate(skills, bases, classes))
	for expected: String in ["earned, not selectable", "needs fantasy_text", "not a selectable base", "bad modifier"]:
		assert_true(text.contains(expected), "expected '%s' in: %s" % [expected, text])
	bad.selectable = false
	bad.promotes_from = &"fighter"
	text = " | ".join(bad.validate(skills, bases, classes))
	assert_true(text.contains("weapon_families must include the base's"), "families must be a superset: " + text)
	bad.skill_pool = [&"fire_wall"]
	text = " | ".join(bad.validate(skills, bases, classes))
	assert_true(text.contains("which this class can't learn"), "a subclass can't hang a skill off another class's tree: " + text)


func test_every_subclass_is_valid() -> void:
	var subs: Array = GameContent.classes().values().filter(func(c: ClassDefinition) -> bool: return c.is_subclass())
	assert_eq(subs.size(), 18, "eighteen subclasses")
	for c: ClassDefinition in subs:
		assert_eq(c.validate(GameContent.skills(), GameContent.item_bases(), GameContent.classes()), PackedStringArray(), String(c.id))
		assert_false(c.selectable, "%s is earned" % c.id)
		# The Pyromancer took the whole fire school from the base Mage (playtest 2026-12-19).
		assert_eq(c.skill_pool.size(), 5 if c.id == &"pyromancer_fire" else 2, "%s: its new skills" % c.id)
		assert_true(Promotion.bonus_lines(c).size() > 0 and Promotion.downside_lines(c).size() > 0, "%s has a bonus and a downside" % c.id)
		for s in c.skill_pool:
			var def := GameContent.skill(s)
			assert_true(def != null and not def.generic, "%s: %s is a class skill" % [c.id, s])
	for c in GameContent.selectable_classes():
		assert_false((c as ClassDefinition).is_subclass(), "the Casting Call offers bases only")
