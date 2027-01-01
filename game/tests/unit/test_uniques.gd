extends TestCase
## Celebrity uniques (rarity 5): the roll path, once-per-season tracking, saves and each signature hook.


func _roll_legendaries(uniques: Array, bonus: float, n: int) -> Array[Item]:
	var out: Array[Item] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for _i in n:
		var item := LootRoller.roll(rng, 8, GameContent.item_bases().values(), GameContent.affixes().values(),
			[], 0.0, Item.Rarity.LEGENDARY, [], &"", uniques, bonus)
		out.append(item)
	return out


func test_legendary_can_upgrade_into_an_available_unique() -> void:
	var pool := UniqueDefinition.available(GameContent.uniques().values(), 8, &"velocorp", [])
	assert_true(pool.size() >= 3, "several uniques are open to velocorp at depth 8")
	var items := _roll_legendaries(pool, 0.0, 300)
	var found := items.filter(func(i: Item) -> bool: return i.rarity == Item.Rarity.UNIQUE)
	assert_true(found.size() > 20 and found.size() < 120, "about %d%% upgrade (%d of 300)" % [LootRoller.UNIQUE_CHANCE * 100, found.size()])
	var boxed := _roll_legendaries(pool, LootBox.UNIQUE_BONUS, 300).filter(func(i: Item) -> bool: return i.rarity == Item.Rarity.UNIQUE)
	assert_true(boxed.size() > found.size(), "tier-3+ boxes upgrade more often")
	var u: Item = found[0]
	var def := GameContent.uniques().get(u.unique) as UniqueDefinition
	assert_true(def != null)
	assert_eq(u.name, def.display_name)
	assert_eq(u.base, def.base)
	assert_eq(u.color(), Item.RARITY_COLORS[Item.Rarity.UNIQUE])
	assert_eq(u.rarity_name(), "Celebrity")
	assert_true(u.signature_text() != "")
	for m in def.fixed_mods:
		assert_true(u.mods.has(m), "fixed mod %s present" % m)
	var floor_size: int = GameContent.item_bases()[def.base].implicits.size() + def.fixed_mods.size() + 2
	# Two affixes, each of which may carry a drawback line.
	assert_true(u.mods.size() >= floor_size and u.mods.size() <= floor_size + 2, "implicits, fixed mods, two affixes (+drawbacks)")
	assert_true(u.sell_value() > Item.new().sell_value())


func test_no_unique_without_a_pool_or_below_legendary() -> void:
	for item in _roll_legendaries([], 1.0, 50):
		assert_true(item.rarity == Item.Rarity.LEGENDARY and item.unique == &"")
	var pool := UniqueDefinition.available(GameContent.uniques().values(), 8, &"velocorp", [])
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for _i in 40:
		var item := LootRoller.roll(rng, 8, GameContent.item_bases().values(), GameContent.affixes().values(), [], 0.0, Item.Rarity.RARE, [], &"", pool, 1.0)
		if item.rarity != Item.Rarity.LEGENDARY and item.rarity != Item.Rarity.UNIQUE:
			assert_eq(item.unique, &"")


func test_availability_respects_depth_show_and_season() -> void:
	var all := GameContent.uniques().values()
	var shallow := UniqueDefinition.available(all, 1, &"velocorp", [])
	assert_eq(shallow.size(), 0, "nothing before min_depth")
	var velo := UniqueDefinition.available(all, 9, &"velocorp", [])
	assert_true(velo.any(func(u: UniqueDefinition) -> bool: return u.id == &"employee_plaque"))
	assert_false(velo.any(func(u: UniqueDefinition) -> bool: return u.id == &"directors_chair"), "gravemark-only")
	var grave := UniqueDefinition.available(all, 9, &"gravemark", [])
	assert_true(grave.any(func(u: UniqueDefinition) -> bool: return u.id == &"directors_chair"))
	var taken := UniqueDefinition.available(all, 9, &"gravemark", ["directors_chair"])
	assert_eq(taken.size(), grave.size() - 1, "a found unique is gone for the season")


func test_season_tracks_found_uniques_and_saves_them() -> void:
	var run := RunState.create(77, GameContent.org(&"velocorp"))
	run.note_unique(&"hosts_boom_mic")
	run.note_unique(&"hosts_boom_mic")
	assert_eq(run.uniques_found, ["hosts_boom_mic"] as Array[String])
	var back := RunState.from_dict(JSON.parse_string(JSON.stringify(run.to_dict())))
	assert_eq(back.uniques_found, ["hosts_boom_mic"] as Array[String])
	var old := run.to_dict()
	old.erase("uniques_found")
	assert_eq(RunState.from_dict(old).uniques_found.size(), 0, "old saves load")


func test_item_round_trip_keeps_the_unique() -> void:
	var pool := UniqueDefinition.available(GameContent.uniques().values(), 8, &"velocorp", [])
	var item: Item = _roll_legendaries(pool, 1.0, 5)[0]
	assert_true(item.unique != &"")
	var back := Item.from_dict(JSON.parse_string(JSON.stringify(item.to_dict())))
	assert_eq([back.unique, back.rarity, back.name, back.mods], [item.unique, Item.Rarity.UNIQUE, item.name, item.mods])
	assert_eq(back.power(), item.power())
	assert_eq(Item.from_dict({"rarity": 99}).rarity, Item.Rarity.UNIQUE, "rarity is clamped to the known range")


func test_build_lists_the_worn_powers() -> void:
	var b := CharacterBuild.new()
	var item := Item.new()
	item.slot = &"amulet"
	item.unique = &"employee_plaque"
	b.equipment[&"amulet"] = item
	var plain := Item.new()
	plain.slot = &"ring"
	b.equipment[&"ring"] = plain
	assert_eq(b.powers(), [&"tenure"])


func test_every_signature_has_a_unique() -> void:
	var used := {}
	for u: UniqueDefinition in GameContent.uniques().values():
		assert_false(used.has(u.signature_id), "%s: signature used twice" % u.id)
		used[u.signature_id] = true
	for id in ItemPowers.IDS:
		assert_true(used.has(id), "%s has an item" % id)


func test_hit_multipliers() -> void:
	assert_almost(ItemPowers.hit_multiplier([], 9, true, &"undead"), 1.0)
	assert_almost(ItemPowers.hit_multiplier([&"tenure"], 1, false, &"flesh"), 1.0)
	assert_almost(ItemPowers.hit_multiplier([&"tenure"], 3, false, &"flesh"), 1.06)
	assert_almost(ItemPowers.hit_multiplier([&"tenure"], 20, false, &"flesh"), 1.0 + ItemPowers.TENURE_MAX, 0.0001, "capped")
	assert_almost(ItemPowers.hit_multiplier([&"scrutiny"], 1, true, &"flesh"), 1.35)
	assert_almost(ItemPowers.hit_multiplier([&"scrutiny"], 1, false, &"flesh"), 1.0)
	assert_almost(ItemPowers.hit_multiplier([&"grave_dust"], 1, false, &"undead"), 1.25)
	assert_almost(ItemPowers.hit_multiplier([&"grave_dust"], 1, false, &"construct"), 1.0)
	assert_almost(ItemPowers.taken_multiplier([&"grave_dust"], &"flesh"), 1.1)
	assert_almost(ItemPowers.taken_multiplier([&"grave_dust"], &"undead"), 1.0)
	assert_almost(ItemPowers.taken_multiplier([], &"flesh"), 1.0)


func test_status_powers() -> void:
	var mic := [&"screech"]
	var stuns := 0
	for n in range(1, 13):
		if ItemPowers.hit_status(mic, n).has("stun_time"):
			stuns += 1
	assert_eq(stuns, 3, "every 4th of 12 hits")
	assert_false(ItemPowers.hit_status(mic, 3).has("stun_time"))
	assert_almost(float(ItemPowers.hit_status(mic, 4).stun_time), 0.4)
	var soup := ItemPowers.hit_status([&"cursed_ladle"], 1)
	assert_true(soup.has("burn_dps") and soup.has("slow"))
	assert_true(float(soup.slow) <= 0.25, "slows at most a quarter")
	assert_true(ItemPowers.hit_status([], 4).is_empty())


func test_utility_powers() -> void:
	assert_true(ItemPowers.ignores_hit([&"kneepads"], false))
	assert_false(ItemPowers.ignores_hit([&"kneepads"], true), "only the first")
	assert_false(ItemPowers.ignores_hit([], false))
	assert_true(ItemPowers.resets_dodge_on_kill([&"encore"]))
	assert_false(ItemPowers.resets_dodge_on_kill([]))
	assert_almost(ItemPowers.gold_heal([&"residuals_clause"]), 2.0)
	assert_almost(ItemPowers.gold_heal([]), 0.0)
	var spec := DamageSpec.new(10.0, 3.0)
	spec.status = {"slow": 0.1}
	var c := spec.copy()
	c.amount = 20.0
	c.status["burn_dps"] = 1.0
	assert_almost(spec.amount, 10.0)
	assert_false(spec.status.has("burn_dps"), "the copy does not touch the shared spec")


func test_a_gift_is_given_and_never_found() -> void:
	var gift := GameContent.uniques()[&"clems_ice_mitts"] as UniqueDefinition
	assert_true(gift.reward_only)
	assert_false(UniqueDefinition.available(GameContent.uniques().values(), 9, &"gravemark", []).has(gift))
	var rng := RandomNumberGenerator.new()
	for depth in [1, 2, 9]:
		var item := LootRoller.make_unique(rng, gift, depth)
		assert_true(item != null and item.unique == gift.id and item.name == gift.display_name, "made to order at depth %d" % depth)
	assert_eq(ItemPowers.struck_status([&"cold_hands"]), ItemPowers.COLD_STATUS)
	assert_true(ItemPowers.struck_status([&"tenure"]).is_empty())
