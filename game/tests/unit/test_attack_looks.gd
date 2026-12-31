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


## Flurry ends in a somersault: up on a blow that lands, down on the last one, never in the air for longer than the
## attack itself takes (it is only a picture, so it has no time of its own). At rank 3 it goes twice round.
func test_a_flurry_comes_down_on_its_last_blow() -> void:
	var def := GameContent.skill(&"flurry")
	for rank: int in [1, 3]:
		var p := def.params_at(rank)
		var steps: Array = []
		for i in int(p.swings):
			steps.append({"windup": p.windup, "active": p.active, "recovery": p.recovery})
		var flip := AttackLook.flip(p, steps)
		assert_false(flip.is_empty(), "rank %d somersaults" % rank)
		assert_true(int(flip.from) >= 1 and int(flip.from) < steps.size() - 1, "rank %d starts on its feet and lands on the last blow" % rank)
		assert_eq(int(flip.turns), 2 if rank == 3 else 1, "rank %d: times round" % rank)
		var one := float(p.windup) + float(p.active) + float(p.recovery)
		assert_almost(float(flip.time), one * (steps.size() - 1 - int(flip.from)), 0.001, "rank %d: in the air from blow to blow" % rank)
		assert_true(float(flip.time) / int(flip.turns) >= 0.2, "rank %d: slow enough to see" % rank)
	assert_true(AttackLook.flip(GameContent.skill(&"palm_strike").params, [{}, {}, {}]).is_empty(), "nobody else does")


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
