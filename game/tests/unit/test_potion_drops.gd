extends TestCase
## Potions, the belt they hang on, and PotionDrops: nobody goes long without one early on, and they thin out.


## The kill numbers at which a potion of `family` fell.
func _drops(depth: int, kills: int, seed_: int, family: StringName = Potions.HEAL) -> Array[int]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var drops := PotionDrops.new()
	var out: Array[int] = []
	for i in kills:
		for id in drops.on_kill(depth, rng):
			if Potions.family(id) == family:
				out.append(i + 1)
	return out


func test_never_a_long_wait() -> void:
	for family: StringName in [Potions.HEAL, Potions.MANA]:
		for depth: int in [1, 2, 3, 5, 9]:
			var pace := PotionDrops.pace(depth, family)
			for s in 20:
				var at := _drops(depth, 200, s, family)
				assert_true(at[0] <= ceili(pace.y * PotionDrops.FIRST_SHARE), "the first %s comes early (depth %d)" % [family, depth])
				for i in range(1, at.size()):
					var gap := at[i] - at[i - 1]
					assert_true(gap >= pace.x and gap <= pace.y, "gap %d at depth %d" % [gap, depth])


func test_thins_out_with_depth() -> void:
	assert_true(_drops(1, 300, 4).size() > _drops(3, 300, 4).size())
	assert_true(_drops(3, 300, 4).size() > _drops(6, 300, 4).size())
	assert_eq(_drops(2, 100, 9), _drops(2, 100, 9), "same seed, same drops")


func test_bosses_carry_a_rejuvenation_potion() -> void:
	var rng := RandomNumberGenerator.new()
	assert_true(PotionDrops.new().on_kill(3, rng, false, true).has(&"rejuv_1"))
	assert_true(PotionDrops.new().on_kill(Potions.FULL_REJUV_DEPTH, rng, false, true).has(&"rejuv_2"))
	assert_eq(_drops(9, 300, 2, Potions.REJUV), [] as Array[int], "nobody ordinary does")


func test_early_chests_always_hold_a_healing_one() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var deep := 0
	for i in 200:
		assert_true(PotionDrops.in_chest(PotionDrops.CHEST_SURE_DEPTH, rng).any(_heals))
		deep += int(PotionDrops.in_chest(PotionDrops.CHEST_SURE_DEPTH + 1, rng).any(_heals))
	assert_true(deep > 60 and deep < 140, "about half of the deeper ones (%d)" % deep)


func _heals(id: StringName) -> bool:
	return Potions.family(id) == Potions.HEAL


func test_every_potion_is_complete_and_has_a_picture() -> void:
	for id: StringName in Potions.ALL:
		assert_true(Potions.FAMILIES.has(Potions.family(id)) and Potions.share(id) > 0.0 and Potions.value(id) > 0, String(id))
		assert_true(Potions.text_of(id) != "" and Potions.effect_text(id) != "", String(id))
		assert_true(LotIconMeta.ORDER.has(id), "%s has no picture (art/lot_icons.py)" % id)
	for depth in range(1, 15):
		for family: StringName in [Potions.HEAL, Potions.MANA]:
			assert_true(Potions.has(Potions.at_depth(family, depth)))
	assert_eq([Potions.size_at(1), Potions.size_at(2), Potions.size_at(3), Potions.size_at(99)], [1, 1, 2, 4], "bigger bottles deeper down")


func test_the_belt_fills_by_colour() -> void:
	var belt := PotionBelt.new()
	for id: StringName in [&"heal_1", &"mana_1", &"heal_2", &"heal_1", &"heal_1", &"rejuv_1"]:
		assert_true(belt.add(id), String(id))
	assert_eq(belt.to_array(), [["heal_1", "heal_2", "heal_1"], ["mana_1"], ["heal_1"], ["rejuv_1"]])
	assert_eq(belt.take(0), &"heal_1", "the bottom one first")
	assert_eq(belt.next(0), &"heal_2", "the rest move down")
	assert_eq(belt.take(1), &"mana_1")
	assert_eq(belt.take(1), &"", "an empty column has nothing to drink")


func test_no_colour_takes_the_whole_belt() -> void:
	for family in Potions.FAMILIES:
		var belt := PotionBelt.new()
		var id := StringName("%s_1" % family)
		while belt.add(id):
			pass
		assert_eq(belt.count(), 2 * belt.rows, "two columns, and one each for the others")
		for other in Potions.FAMILIES:
			if other != family:
				assert_true(belt.room_for(StringName("%s_1" % other)) >= 0, "%s still fits beside %s" % [other, family])


func test_a_bandolier_adds_a_row_and_columns_swap() -> void:
	var belt := PotionBelt.new()
	belt.rows += 1
	for i in 4:
		belt.add(&"heal_1")
	assert_eq(belt.column(0).size(), 4)
	belt.swap(0, 3)
	assert_eq([belt.next(0), belt.column(3).size()], [&"", 4])
	belt.add(&"heal_2")
	assert_eq(belt.next(0), &"heal_2", "a full column opens another")


func test_a_belt_survives_a_save_and_bad_data() -> void:
	var belt := PotionBelt.new()
	belt.load_array([["heal_1", "nonsense", "mana_1", "heal_3"], "what", ["rejuv_2"]])
	assert_eq(belt.to_array(), [["heal_1", "heal_3"], [], ["rejuv_2"], []])
	belt.load_array(null)
	assert_eq(belt.count(), 0)


func test_two_potions_last_longer_not_faster() -> void:
	var pour := PotionPour.new()
	pour.add(30.0, 3.0)
	pour.add(30.0, 3.0)
	assert_almost(pour.tick(1.0), 10.0)
	assert_almost(pour.seconds_left(), 5.0)
	var got := 10.0
	for i in 100:
		got += pour.tick(0.1)
	assert_almost(got, 60.0)
	assert_false(pour.active())
