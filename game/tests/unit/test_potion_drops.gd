extends TestCase
## PotionDrops: nobody goes long without a potion early on, and they thin out with depth.


func _drops(depth: int, kills: int, seed_: int) -> Array[int]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var drops := PotionDrops.new()
	var out: Array[int] = []
	for i in kills:
		if drops.on_kill(depth, rng):
			out.append(i + 1)
	return out


func test_never_a_long_wait() -> void:
	for depth: int in [1, 2, 3, 5, 9]:
		var pace := PotionDrops.pace(depth)
		for s in 30:
			var at := _drops(depth, 200, s)
			assert_true(at[0] <= ceili(pace.y * PotionDrops.FIRST_SHARE), "the first one comes early (depth %d)" % depth)
			for i in range(1, at.size()):
				var gap := at[i] - at[i - 1]
				assert_true(gap >= pace.x and gap <= pace.y, "gap %d at depth %d" % [gap, depth])


func test_thins_out_with_depth() -> void:
	assert_true(_drops(1, 300, 4).size() > _drops(3, 300, 4).size())
	assert_true(_drops(3, 300, 4).size() > _drops(6, 300, 4).size())
	assert_eq(_drops(2, 100, 9), _drops(2, 100, 9), "same seed, same drops")


func test_early_chests_always_hold_one() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var deep := 0
	for i in 200:
		assert_true(PotionDrops.in_chest(PotionDrops.CHEST_SURE_DEPTH, rng))
		deep += int(PotionDrops.in_chest(PotionDrops.CHEST_SURE_DEPTH + 1, rng))
	assert_true(deep > 60 and deep < 140, "about half of the deeper ones (%d)" % deep)
