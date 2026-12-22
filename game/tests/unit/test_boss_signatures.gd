extends TestCase
## No two bosses fight the same way (playtest 2026-12-21): each has its own signature (BossSignature), its own
## list of moves and its own second stage in words. The `bosses` scenario plays every one of them.


func _bosses() -> Array[EnemyDefinition]:
	var out: Array[EnemyDefinition] = []
	for file in DirAccess.get_files_at("res://data/enemies"):
		var def := load("res://data/enemies/" + file.trim_suffix(".remap")) as EnemyDefinition
		if def and def.behavior == &"boss":
			out.append(def)
	return out


func test_every_boss_fights_its_own_way() -> void:
	var seen := {}
	var bosses := _bosses()
	assert_true(bosses.size() >= 11, "found the bosses")
	for def in bosses:
		var moves: Array[String] = []
		for m in def.boss_moves:
			moves.append(String(m))
		moves.sort()
		for key: String in ["signature " + def.signature, "moves " + ",".join(moves), "title " + def.phase_title, "bark " + def.phase_bark]:
			assert_false(seen.has(key), "%s shares '%s' with %s" % [def.id, key, seen.get(key, "")])
			seen[key] = def.id


func test_every_signature_has_a_script_a_boss_and_a_shout() -> void:
	var used := {}
	for def in _bosses():
		used[def.signature] = true
		assert_true((Boss.SHOUTS.get(def.id, {}) as Dictionary).has(&"signature"), "%s announces its signature" % def.id)
		for m in def.boss_moves:
			assert_true((Boss.SHOUTS[def.id] as Dictionary).has(m), "%s announces its %s" % [def.id, m])
	for id: StringName in EnemyDefinition.SIGNATURES:
		assert_true(BossSignature.KINDS.has(id), "%s is built" % id)
		assert_true(used.has(id), "%s belongs to a boss" % id)
		assert_true(ResourceLoader.exists("%s/%s.gd" % [BossSignature.DIR, BossSignature.KINDS.get(id, "")]), "%s has a script" % id)
	assert_eq(BossSignature.KINDS.size(), EnemyDefinition.SIGNATURES.size(), "no signature without a bestiary line")


func test_a_boss_without_a_signature_is_rejected() -> void:
	var def := (load("res://data/enemies/the_gravy.tres") as EnemyDefinition).duplicate() as EnemyDefinition
	assert_eq(def.validate(), PackedStringArray(), "valid as shipped")
	def.signature = &""
	assert_true(def.validate().size() > 0, "needs a signature")


func test_only_the_regional_manager_calls_an_all_hands() -> void:
	for def in _bosses():
		assert_eq(def.phase_title.contains("ALL-HANDS"), def.id == &"regional_manager", "%s" % def.id)
