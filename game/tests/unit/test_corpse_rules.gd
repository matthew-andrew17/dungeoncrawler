extends TestCase
## Corpse-run death (CorpseRules, campaign step C2): the fee, the gown kit, putting the gear back on and
## the Retrieval Service's price.


func _geared() -> CharacterBuild:
	var build := CharacterBuild.create(&"human")
	build.set_class(&"fighter")
	var bases := GameContent.item_bases()
	for id: StringName in bases:
		var base := bases[id] as ItemBaseDefinition
		if base.slot != &"weapon" and build.equipped(base.slot) == null:
			build.take(LootRoller.make_basic(base))
	build.bag.append(LootRoller.make_basic(bases[build.equipped(&"weapon").base]))
	return build


func test_reprint_fee_takes_a_share() -> void:
	assert_eq(CorpseRules.reprint_fee(100), 25)
	assert_eq(CorpseRules.reprint_fee(3), 0)
	assert_eq(CorpseRules.reprint_fee(0), 0)


func test_retrieval_never_strands_you() -> void:
	assert_eq(CorpseRules.retrieval_price(80, 500), 80, "list price when you can afford it")
	assert_eq(CorpseRules.retrieval_price(80, 30), 30, "capped at what you carry")
	assert_eq(CorpseRules.retrieval_price(80, 0), CorpseRules.RETRIEVAL_MIN, "never free")


func test_strip_leaves_the_gown_kit() -> void:
	var build := _geared()
	var worn := build.equipment.size()
	var carried := build.bag.size()
	assert_true(worn >= 2, "the test build wears more than a weapon")
	var held := CorpseRules.strip(build)
	assert_eq((held.equipment as Dictionary).size(), worn, "the corpse keeps everything worn")
	assert_eq((held.bag as Array).size(), carried, "and the bag")
	assert_eq(build.bag.size(), 0)
	assert_eq(build.equipment.size(), 1, "only the gown weapon")
	assert_eq(build.equipped(&"weapon").base, build.class_def().starting_weapon)
	assert_true(build.equipped(&"weapon") == held.gown)


func test_restore_puts_it_back_and_bags_new_finds() -> void:
	var build := _geared()
	var before: Dictionary = build.equipment.duplicate()
	var held := CorpseRules.strip(build)
	# Something found in the gown, in a slot the corpse also fills.
	var slot: StringName = (before.keys().filter(func(s: StringName) -> bool: return s != &"weapon"))[0]
	var found := LootRoller.make_basic(GameContent.item_bases()[before[slot].base])
	build.equipment[slot] = found
	var left := CorpseRules.restore(build, held)
	assert_true(CorpseRules.is_empty(left))
	for s: StringName in before:
		assert_true(build.equipped(s) == before[s], "slot %s back on" % s)
	assert_true(build.bag.has(found), "the gown-era find goes to the bag")
	assert_false(build.bag.has(held.gown), "the gown weapon is handed back")


func test_full_bag_leaves_the_rest_on_the_corpse() -> void:
	var build := _geared()
	var carried := build.bag.size()
	var held := CorpseRules.strip(build)
	var filler := LootRoller.make_basic(GameContent.item_bases()[build.equipped(&"weapon").base])
	for i in CharacterBuild.BAG_SIZE:
		build.bag.append(filler)
	var left := CorpseRules.restore(build, held)
	assert_false(CorpseRules.is_empty(left), "the old bag doesn't fit")
	assert_eq((left.bag as Array).size(), carried)
	assert_true(build.equipped(&"weapon") != null, "never left unarmed")


func test_a_saved_corpse_restores_everything_it_held() -> void:
	var build := _geared()
	var worn := build.equipment.duplicate()
	var carried := build.bag.size()
	var held := CorpseRules.strip(build)
	var saved: Variant = JSON.parse_string(JSON.stringify(CorpseRules.held_to_dict(held)))
	var loaded := CorpseRules.held_from_dict(saved)
	assert_eq((loaded.equipment as Dictionary).size(), worn.size(), "every worn slot survives a save")
	assert_eq((loaded.bag as Array).size(), carried, "and the bag")
	var left := CorpseRules.restore(build, loaded)
	assert_true(CorpseRules.is_empty(left), "it all goes back on")
	for slot: StringName in worn:
		assert_eq(build.equipped(slot).base, (worn[slot] as Item).base, "slot %s" % slot)
	assert_true(CorpseRules.is_empty(CorpseRules.held_from_dict({"equipment": "junk", "bag": 3})), "bad data reads as empty")
