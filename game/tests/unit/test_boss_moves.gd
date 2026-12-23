extends TestCase
## Every boss's ordinary attacks are its own (BossMoves; review 2026-12-23: all bosses shared the same five).


func _bosses() -> Array[EnemyDefinition]:
	var out: Array[EnemyDefinition] = []
	for file in DirAccess.get_files_at("res://data/enemies"):
		var def := load("res://data/enemies/" + file.trim_suffix(".remap")) as EnemyDefinition
		if def and def.behavior == &"boss":
			out.append(def)
	return out


func test_the_table_is_sound() -> void:
	assert_eq(BossMoves.validate(), PackedStringArray(), "BossMoves")
	for id: StringName in BossMoves.MOVES:
		var move := BossMoves.of(id)
		assert_true(AttackSounds.BOSS_MOVES.has(move.sound), "%s has a sound" % id)
		for phase in [1, 2]:
			for b: Dictionary in BossMoves.beats(BossMoves.of(id, phase)):
				assert_true(BossFx.LOOKS.has(b.get("look", &"")), "%s: every beat has a look" % id)


func test_no_two_bosses_share_a_move() -> void:
	var owner := {}
	for def in _bosses():
		assert_true(def.boss_moves.size() >= 3, "%s has at least three moves" % def.id)
		var close := false
		var far := false
		for m in def.boss_moves:
			assert_false(owner.has(m), "%s: %s already belongs to %s" % [def.id, m, owner.get(m, "")])
			owner[m] = def.id
			var move := BossMoves.of(m)
			close = close or float(move.near) <= 0.0
			far = far or float(move.far) >= 170.0
		assert_true(close and far, "%s can answer someone close and someone far" % def.id)
	for id: StringName in BossMoves.MOVES:
		assert_true(owner.has(id), "%s belongs to a boss" % id)


func test_no_two_moves_work_alike() -> void:
	# What a move does, without its numbers' names: shapes and timing for beats, the tricks for the rest.
	var seen := {}
	for id: StringName in BossMoves.MOVES:
		var move := BossMoves.of(id)
		var print_ := ""
		match BossMoves.mode(move):
			&"beats":
				for b: Dictionary in move.beats:
					print_ += "%s%s%d@%d " % [b.kind, b.angles, int(float(b.r) / 20.0), int(float(b.at) * 4.0)]
			&"rush":
				var rush: Dictionary = move.rush.duplicate()
				rush.erase("speed")
				print_ = "%s %s" % [rush, move.has("then")]
			_:
				var part: Dictionary = move[BossMoves.mode(move)]
				print_ = "%s %s %s %s %s" % [part.get("at", ""), part.get("fan", 0.0), part.get("gap", 0.0), part.get("returns", false), part.get("bounces", 0)]
		assert_false(seen.has(print_), "%s works like %s" % [id, seen.get(print_, "")])
		seen[print_] = id


func test_half_health_changes_a_move() -> void:
	assert_eq(int(BossMoves.of(&"pivot").rush.runs), 3, "three pivots")
	assert_eq(int(BossMoves.of(&"pivot", 2).rush.runs), 4, "then four")
	assert_eq(BossMoves.of(&"desk_slam", 2), BossMoves.of(&"desk_slam"), "no change, same move")


func test_the_safe_places_are_safe() -> void:
	var forks: Array = BossMoves.of(&"forks_up").beats
	assert_false(MeleePattern.hits(forks[0], Vector2.RIGHT, Vector2(60, 0)), "between the forks")
	assert_true(MeleePattern.hits(forks[0], Vector2.RIGHT, Vector2(60, 17)), "on a fork")
	assert_true(MeleePattern.hits(forks[1], Vector2.RIGHT, Vector2(60, 0)), "but not twice")
	var arm: Dictionary = BossMoves.of(&"scale_arm").beats[0]
	assert_false(MeleePattern.hits(arm, Vector2.RIGHT, Vector2(24, 0)), "under the arm")
	assert_true(MeleePattern.hits(arm, Vector2.RIGHT, Vector2(60, 0)), "in its way")
	var denied: Dictionary = BossMoves.of(&"denied").beats[0]
	assert_true(MeleePattern.hits(denied, Vector2.RIGHT, Vector2.ZERO), "on the cross")
	assert_false(MeleePattern.hits(denied, Vector2.RIGHT, Vector2(34, 0)), "beside it")


func test_volleys_land_where_they_say() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var to := Vector2(100, 0)
	var rank := BossMoves.lob_spots(BossMoves.of(&"loose").lobs, Vector2.ZERO, to, Vector2(100, 40), rng)
	assert_eq(rank.size(), 6, "six bolts")
	for p in rank:
		assert_almost(p.x, 100.0, 0.1, "in a rank across the way")
	var cross: Dictionary = BossMoves.of(&"flat_packs").lobs
	var first := BossMoves.lob_spots(cross, Vector2.ZERO, to, to, rng)
	for p in BossMoves.second_wave(cross, Vector2.ZERO, to, first):
		for q in first:
			assert_true(p.distance_to(q) > 20.0, "the second wave falls between the first")

## Nobody should have to read the boss bar to know which boss this is, or which half of the fight.
func test_every_boss_has_a_pose_per_attack_and_a_second_look() -> void:
	for def in _bosses():
		var worn := StringName("%s_2" % def.sprite)
		assert_true(SpriteMeta.SHEETS.has(worn), "%s has a half-health look" % def.id)
		var sheets: Array[StringName] = [def.sprite, worn]
		for sheet in sheets:
			if not SpriteMeta.SHEETS.has(sheet):
				continue
			var anims: Dictionary = SpriteMeta.SHEETS[sheet].anims
			for m in def.boss_moves:
				for part: String in ["windup", "attack"]:
					assert_true(anims.has("%s_%s" % [part, BossMoves.of(m).pose]), "%s: %s pose for %s" % [sheet, part, m])
		if SpriteMeta.SHEETS.has(worn):
			assert_eq(SpriteMeta.SHEETS[worn].frame, SpriteMeta.SHEETS[def.sprite].frame, "%s: both looks stand on the same spot" % def.id)
			assert_eq(SpriteMeta.SHEETS[worn].origin, SpriteMeta.SHEETS[def.sprite].origin, "%s: both looks stand on the same spot" % def.id)


func test_every_boss_has_a_floor() -> void:
	var sheet := load("res://assets/sprites/arena_floors.png") as Texture2D
	var source := FileAccess.get_file_as_string("res://entities/props/arena_floor.gd")
	for def in _bosses():
		assert_true(source.contains('&"%s"' % def.id), "%s has an arena floor" % def.id)
	assert_eq(Vector2i(sheet.get_size()), Vector2i(224, 112 * _bosses().size()))
