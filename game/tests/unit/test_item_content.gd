extends TestCase
## Item content pass (ITEM_PLAN I1/I2): armour weights, home-set drops, rarity-gated affixes, drawbacks.


func _rng(seed_value: int = 1) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func test_armour_weights_trade_speed_and_armour() -> void:
	for base: ItemBaseDefinition in GameContent.item_bases().values():
		if not ItemBaseDefinition.ARMOUR_SLOTS.has(base.slot):
			assert_eq(base.weight, &"medium", "%s: only armour has a weight" % base.id)
			continue
		var speed := 0.0
		for m in ModifierText.parse_all(base.implicits):
			if m.stat == StatBlock.MOVE_SPEED:
				speed += m.value
		if base.weight == &"heavy":
			assert_true(speed < 0.0, "%s: heavy armour costs move speed" % base.id)
		if base.weight == &"light" and base.slot != &"hands":
			assert_true(speed > 0.0, "%s: light armour adds move speed" % base.id)


func test_every_armour_slot_has_all_three_weights_covered() -> void:
	var seen := {}
	for base: ItemBaseDefinition in GameContent.item_bases().values():
		if ItemBaseDefinition.ARMOUR_SLOTS.has(base.slot):
			seen[base.weight] = true
	for w in ItemBaseDefinition.WEIGHTS:
		assert_true(seen.has(w), "no %s armour" % w)


func test_home_biome_bases_drop_twice_as_often_on_their_set() -> void:
	var bases: Array = GameContent.item_bases().values()
	var home := 0
	var away := 0
	var rng := _rng(11)
	for i in 24000:
		if LootRoller.pick_base(rng, 9, bases, [], [], &"sewers").id == &"wader_boots":
			home += 1
		if LootRoller.pick_base(rng, 9, bases, [], [], &"showroom").id == &"wader_boots":
			away += 1
	assert_true(home > away * 1.6 and home < away * 2.5, "sewers %d vs showroom %d" % [home, away])


func test_each_biome_armour_base_has_a_home() -> void:
	var homes := {}
	for base: ItemBaseDefinition in GameContent.item_bases().values():
		for h in base.home_biomes:
			homes[h] = true
	for biome in ["sewers", "cubicle_farm", "hollowmere_manor", "ossuary_set", "loading_docks", "showroom",
			"grounds", "kitchens", "archive", "condemned_wing"]:
		assert_true(homes.has(StringName(biome)), "no armour base at home in %s" % biome)


func test_rare_only_affixes_never_roll_on_low_rarity() -> void:
	var bases: Array = GameContent.item_bases().values()
	var affixes: Array = GameContent.affixes().values()
	var gated := {}
	for a: AffixDefinition in affixes:
		if a.min_rarity > 0:
			gated[a.label] = a.min_rarity
	assert_true(gated.size() >= 5, "expected several rarity-gated affixes")
	var rng := _rng(3)
	for i in 600:
		var item := LootRoller.roll(rng, 4, bases, affixes)
		for label: String in gated:
			if item.name.find(label) >= 0:
				assert_true(item.rarity >= int(gated[label]), "%s rolled on rarity %d" % [item.name, item.rarity])


func test_drawback_affixes_add_their_price() -> void:
	var a := AffixDefinition.new()
	a.id = &"t"
	a.label = "Test"
	a.stat = &"armor"
	a.drawback = "move_speed -3%"
	assert_eq(a.validate().size(), 0)
	a.drawback = "bogus +1"
	assert_true(a.validate().size() > 0, "a bad drawback must fail validation")
