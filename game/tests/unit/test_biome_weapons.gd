extends TestCase
## The biome weapons (2026-12-30): three on every set, found nowhere else, each with a trick of its own.


func _local() -> Array:
	return GameContent.item_bases().values().filter(func(b: ItemBaseDefinition) -> bool: return b.is_local())


func _on(biome: StringName) -> Array:
	return _local().filter(func(b: ItemBaseDefinition) -> bool: return b.home_biomes.has(biome))


func test_every_set_has_three_for_three_classes() -> void:
	for file in DirAccess.get_files_at("res://data/biomes"):
		var here := _on(StringName(file.get_basename()))
		assert_eq(here.size(), 3, "%s: three weapons of its own" % file)
		var classes := {}
		for b: ItemBaseDefinition in here:
			for k in b.class_affinity:
				classes[k] = true
		assert_eq(classes.size(), 3, "%s: for three different classes" % file)


func test_every_season_opener_has_one_for_everyone() -> void:
	for pair: Array in [[&"sewers", &"cubicle_farm"], [&"loading_docks", &"showroom"], [&"hollowmere_manor", &"ossuary_set"],
			[&"grounds", &"kitchens"], [&"archive", &"condemned_wing"], [&"wychwood", &"lowfield"]]:
		var classes := {}
		for b: ItemBaseDefinition in _on(pair[0]) + _on(pair[1]):
			for k in b.class_affinity:
				classes[k] = true
		assert_eq(classes.size(), 6, "%s: every base class has a weapon there" % str(pair))


func test_no_two_in_a_family_do_the_same_thing() -> void:
	var seen := {}
	for b: ItemBaseDefinition in _local():
		var key := "%s %s" % [b.family, WeaponTrick.describe(b.trick)]
		assert_false(seen.has(key), "%s does what %s does" % [b.id, seen.get(key, "")])
		seen[key] = b.id
		assert_false(WeaponTrick.describe(b.trick).is_empty(), "%s says what it does" % b.id)


func test_they_look_like_themselves() -> void:
	for b: ItemBaseDefinition in _local():
		assert_eq(PlayerCharacter.WEAPON_LOOKS.get(b.id, ""), String(b.id), "%s has a look of its own" % b.id)
		assert_true(ItemArtMeta.HELD.has(b.id) or WeaponArt.BOW_LOOKS.has(String(b.id)), "%s is painted in the hand" % b.id)
		assert_true(PlayerCharacter.SWING_ARCS.has(String(b.id)), "%s has a swing" % b.id)


func test_they_only_turn_up_at_home() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var bases: Array = GameContent.item_bases().values()
	var found := {}
	for i in 6000:
		var b := LootRoller.pick_base(rng, 1, bases, [&"fists"], [&"monk"], &"sewers")
		if b.is_local():
			assert_true(b.home_biomes.has(&"sewers"), "%s in the Sewers" % b.id)
			found[b.id] = int(found.get(b.id, 0)) + 1
		assert_false(LootRoller.pick_base(rng, 9, bases, [], []).is_local(), "nowhere in particular has none")
	assert_eq(found.size(), 3, "all three turn up")
	# Smart loot leans on a Monk's few weapons on floor 1 (half of all drops are fists), so this is the most of any.
	var share := float(found.get(&"rat_traps", 0)) / 6000.0
	assert_true(share > 0.1 and share < 0.45, "a Monk's share of rat traps: %.2f" % share)
	for item in ShopCatalog.roll_stock(rng, 2, bases, GameContent.affixes().values(), [], [], &"archive"):
		var b := GameContent.item_bases()[item.base] as ItemBaseDefinition
		assert_true(b.found_on(&"archive"), "the shop stocks its own set's: %s" % item.base)


func test_a_trick_folds_into_the_attack() -> void:
	var p := {"knockback": 140.0, "bleed_dps": 3.0, "bleed_time": 2.5, "wall_slam": 0.7}
	assert_eq(WeaponTrick.folded(p, {}), p)
	assert_almost(WeaponTrick.folded(p, {"pull": 0.5}).knockback, -70.0)
	assert_almost(WeaponTrick.folded(p, {"bleed_dps": 5.0, "bleed_time": 2.0}).bleed_dps, 5.0)
	assert_almost(WeaponTrick.folded(p, {"bleed_dps": 5.0, "bleed_time": 2.0}).bleed_time, 2.5, 0.001, "the longer of the two")
	assert_almost(WeaponTrick.folded(p, {"wall_slam": 0.4}).wall_slam, 1.1)
	assert_eq(WeaponTrick.folded({"chain": 1}, {"chain": 1}).chain, 2)
	assert_almost(p.knockback, 140.0, 0.001, "the skill's own numbers are left alone")


func test_tricks_are_checked() -> void:
	assert_eq(WeaponTrick.validate({"execute": 0.3}, true).size(), 0)
	assert_eq(WeaponTrick.validate({"against_paper": 0.3}, false).size(), 0)
	assert_eq(WeaponTrick.validate({"jazz": 1.0}, false).size(), 1)
	assert_eq(WeaponTrick.validate({"chain": 1}, false).size(), 1, "a sword can't chain")
	assert_eq(WeaponTrick.validate({"pull": 1.0}, true).size(), 1, "a shot can't pull")
	assert_eq(WeaponTrick.validate({"slow": 0.3}, true).size(), 1, "for how long?")


func test_new_riders() -> void:
	assert_almost(HitRiders.multiplier({"fresh": 0.4}, {"target_health": 1.0}), 1.4)
	assert_almost(HitRiders.multiplier({"fresh": 0.4}, {"target_health": 0.8}), 1.0)
	assert_almost(HitRiders.multiplier({"against_paper": 0.4}, {"type": &"paper"}), 1.4)
	assert_almost(HitRiders.multiplier({"against_paper": 0.4}, {"type": &"flesh"}), 1.0)
