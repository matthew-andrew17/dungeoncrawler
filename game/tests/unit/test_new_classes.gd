extends TestCase
## The Bard, Rogue and Monk bases: valid kits, resolvable skill trees, starting weapons of the right family,
## signature attacks that exist, and the crowd-control riders their skills carry.

const NEW_CLASSES: Array[StringName] = [&"bard", &"rogue", &"monk"]
const FAMILY := {&"bard": &"lute", &"rogue": &"dagger", &"monk": &"fists"}


func test_each_class_is_valid_and_selectable() -> void:
	for id in NEW_CLASSES:
		var def := GameContent.get_class_def(id)
		assert_true(def != null, "%s exists" % id)
		if def == null:
			continue
		assert_true(def.selectable, "%s is selectable" % id)
		assert_eq(def.validate(GameContent.skills(), GameContent.item_bases()).size(), 0, "%s validates" % id)
		assert_true(GameContent.selectable_classes().has(def), "%s is at the Casting Call" % id)


func test_orders_follow_the_existing_classes() -> void:
	var max_old := -1
	for c: ClassDefinition in GameContent.selectable_classes():
		if not NEW_CLASSES.has(c.id):
			max_old = maxi(max_old, c.order)
	for id in NEW_CLASSES:
		assert_true(GameContent.get_class_def(id).order > max_old, "%s sorts after the older classes" % id)


func test_starting_weapon_and_signature_match_family() -> void:
	for id in NEW_CLASSES:
		var def := GameContent.get_class_def(id)
		var weapon := GameContent.item_bases()[def.starting_weapon] as ItemBaseDefinition
		assert_eq(weapon.family, FAMILY[id], "%s starts with a %s" % [id, FAMILY[id]])
		assert_true(def.weapon_families.has(FAMILY[id]))
		var sig := GameContent.skill(def.signature_for(FAMILY[id]))
		assert_true(sig != null and sig.basic, "%s has a signature basic attack" % id)
		assert_eq(def.starting_attack(GameContent.item_bases()), sig.id)


func test_skill_trees_resolve_and_are_big_enough() -> void:
	for id in NEW_CLASSES:
		var def := GameContent.get_class_def(id)
		assert_true(def.skill_pool.size() >= 6, "%s has a real tree" % id)
		assert_true(def.skill_pool.has(def.starting_skill))
		var reached := {def.starting_skill: true}
		var grew := true
		while grew:
			grew = false
			for s in def.skill_pool:
				var sd := GameContent.skill(s)
				if not reached.has(s) and reached.has(sd.requires if sd.requires != &"" else def.starting_skill):
					reached[s] = true
					grew = true
		assert_eq(reached.size(), def.skill_pool.size(), "%s: every pool skill is reachable from the start" % id)
		assert_true(GameContent.skill(def.dodge_skill).is_movement())


func test_each_family_has_weapon_bases() -> void:
	for id in NEW_CLASSES:
		var count := 0
		for b: ItemBaseDefinition in GameContent.item_bases().values():
			if b.family == FAMILY[id]:
				count += 1
				assert_true(b.class_affinity.has(id), "%s leans toward %s" % [b.id, id])
				assert_true(PlayerCharacter.WEAPON_LOOKS.has(b.id), "%s has a held look" % b.id)
		assert_true(count >= 3, "%s: three weapons" % FAMILY[id])


func test_control_riders_reach_the_spec() -> void:
	var feedback := GameContent.skill(&"feedback")
	assert_true(float(feedback.params_at(1).stun_time) > 0.0)
	assert_true(float(feedback.params_at(3).stun_time) > float(feedback.params_at(1).stun_time))
	assert_true(GameContent.skill(&"smoke_bomb").params.has("vanish_radius"))
	assert_true(float(GameContent.skill(&"rousing_chorus").params.party_radius) > 0.0)
	assert_true(GameContent.skill(&"backstab").params_at(1).ambush > PlayerCharacter.AMBUSH_MULTIPLIER)


func test_kit_dps_sits_in_the_old_band() -> void:
	for depth in [1, 3, 5]:
		var lvl := BalanceSim.expected_level(depth)
		var lo := INF
		var hi := 0.0
		for id: StringName in [&"fighter", &"pyromancer", &"hunter"]:
			var d := BalanceSim.kit_dps(id, lvl)
			lo = minf(lo, d)
			hi = maxf(hi, d)
		for id in NEW_CLASSES:
			var d := BalanceSim.kit_dps(id, lvl)
			assert_true(d >= lo * 0.75 and d <= hi * 1.25, "%s depth %d dps %.1f within %.1f..%.1f" % [id, depth, d, lo, hi])
