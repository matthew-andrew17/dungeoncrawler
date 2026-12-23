extends TestCase
## Attack visuals (review 2026-12-22, Matt: "cool and distinct"): every class's main attack looks its own, every look
## a skill or a mob names exists, and the poses are really on the contestant's sheet.


func test_every_main_attack_looks_its_own() -> void:
	var seen := {}
	for id: StringName in GameContent.classes():
		var def := GameContent.get_class_def(id)
		for family: StringName in def.signature_attacks:
			var skill := GameContent.skill(def.signature_attacks[family])
			var look := "%s %s %s %s" % [skill.damage_type_in(skill.params), skill.params.get("fx", ""), skill.params.get("style", ""), skill.params.get("trail", "")]
			if seen.has(look):
				assert_eq(seen[look], skill.id, "%s and %s look alike (%s)" % [seen[look], skill.id, look])
			seen[look] = skill.id
	assert_true(seen.size() >= 20, "twenty-odd main attacks, twenty-odd looks: %d" % seen.size())


func test_looks_name_poses_the_contestant_has() -> void:
	for sheet: String in ["contestant", "contestant_f"]:
		var anims: Dictionary = SpriteMeta.SHEETS[sheet].anims
		for kind: StringName in AttackLook.KINDS:
			var row: Dictionary = AttackLook.KINDS[kind]
			for pose: StringName in row.poses:
				assert_true(anims.has(String(pose)), "%s: no pose %s on %s" % [kind, pose, sheet])
			for motion: StringName in row.motion:
				assert_true(AttackLook.MOTIONS.has(motion), "%s: motion %s" % [kind, motion])
		for delivery: StringName in AttackLook.DELIVERY_POSES:
			assert_true(anims.has(String(AttackLook.DELIVERY_POSES[delivery])), "%s pose on %s" % [delivery, sheet])
		for id: StringName in GameContent.skills():
			var pose := str(GameContent.skill(id).params.get("pose", ""))
			assert_true(pose == "" or anims.has(pose), "%s: no pose %s on %s" % [id, pose, sheet])


## A main attack that shoots moves the body too, each its own way (review 2026-12-23). Bows have the draw.
func test_every_shot_has_a_body_behind_it() -> void:
	var seen := {}
	for id: StringName in GameContent.skills():
		var def := GameContent.skill(id)
		if def.category != &"attack" or def.delivery != &"projectile" or def.tags.has("bow"):
			continue
		var pose := StringName(str(def.params.get("pose", "")))
		assert_true(AttackLook.POSES.has(pose), "%s: a pose from AttackLook.POSES" % id)
		assert_false(seen.has(pose), "%s and %s move alike" % [id, seen.get(pose, "")])
		seen[pose] = id
	assert_true(seen.size() >= 7, "found the shots: %d" % seen.size())


func test_a_skill_without_a_look_is_refused() -> void:
	assert_false(AttackLook.validate(&"melee_combo", {}).is_empty())
	assert_false(AttackLook.validate(&"buff", {"aura": "sparkles"}).is_empty())
	assert_false(AttackLook.validate(&"dodge", {}).is_empty())
	assert_true(AttackLook.validate(&"dash", {"wake": "dust"}).is_empty())


## Two mobs a contestant meets on one floor may share an attack look only if they don't share the way they attack.
func test_mobs_that_throw_throw_their_own_thing() -> void:
	for file in DirAccess.get_files_at("res://data/biomes"):
		var biome := load("res://data/biomes/" + file.trim_suffix(".remap")) as BiomeDefinition
		var seen := {}
		for kind: StringName in biome.enemies:
			var def := biome.enemies[kind] as EnemyDefinition
			if def.shot != &"":
				assert_false(seen.has(def.shot), "%s: %s and %s both throw a %s" % [biome.id, def.id, seen.get(def.shot, ""), def.shot])
				seen[def.shot] = def.id
