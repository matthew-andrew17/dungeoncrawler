extends TestCase
## Player attacks (review 2026-12-22): every class and subclass has a main attack that works its own way, the
## tricks on a hit (HitRiders) do the sums they claim, and no two attacks in one class are the same thing twice.

## Params that only tune an attack. What's left over says how it works.
const NUMBERS := ["damage", "knockback", "windup", "active", "recovery", "hitstop", "shake", "lunge", "reach", "radius",
	"weapon", "tint", "speed", "range", "interval", "style", "trail", "color", "damage_type", "explosion_noise", "noise",
	"look", "duration", "tick", "max_range", "min_range", "flight", "distance", "swing_share",
	# How it looks (AttackLook) isn't how it works.
	"fx", "aura", "wake", "pose", "hit"]


## What an attack does, leaving out how much: its delivery and every param that isn't just a number.
func _shape(def: SkillDefinition) -> String:
	var keys := {}
	for source: Dictionary in [def.params] + def.params.get("combo", []):
		for key: String in source:
			if not NUMBERS.has(key) and key != "combo":
				keys[key] = true
	if float(def.params.get("knockback", 0.0)) < 0.0:
		keys["pulls in"] = true
	if float(def.params.get("spread", 0.0)) > TAU * 0.7:
		keys["all round"] = true
	if def.delivery == &"melee_combo":
		keys["%d hits" % (def.params.combo as Array).size()] = true
	var list := keys.keys()
	list.sort()
	return "%s %s" % [def.delivery, list]


func _classes() -> Array[ClassDefinition]:
	var out: Array[ClassDefinition] = []
	for base in GameContent.selectable_classes():
		out.append(base)
		out.append_array(Promotion.subclasses_of(base.id))
	return out


func test_every_main_attack_works_its_own_way() -> void:
	var seen := {}
	for def in _classes():
		for id: StringName in def.signature_attacks.values():
			var shape := _shape(GameContent.skill(id))
			assert_true(not seen.has(shape) or seen[shape] == id, "%s and %s are the same attack: %s" % [id, seen.get(shape, ""), shape])
			seen[shape] = id


## Within a class (its base's skills included) no two damaging skills do the same thing.
func test_no_class_has_the_same_skill_twice() -> void:
	for def in _classes():
		var ids: Array[StringName] = def.skill_pool.duplicate()
		if def.promotes_from != &"":
			ids.append_array(GameContent.get_class_def(def.promotes_from).skill_pool)
		var seen := {}
		for id in ids:
			var skill := GameContent.skill(id)
			if skill.damage <= 0.0 or skill.delivery == &"summon" or seen.values().has(id):
				continue
			var shape := _shape(skill)
			assert_false(seen.has(shape), "%s: %s and %s do the same thing: %s" % [def.id, id, seen.get(shape, ""), shape])
			seen[shape] = id


func test_damage_riders_need_their_moment() -> void:
	assert_eq(HitRiders.multiplier({}, {"hurt": 1.0, "behind": true}), 1.0)
	assert_almost(HitRiders.multiplier({"wounded": 0.6}, {"hurt": 0.5}), 1.3)
	assert_almost(HitRiders.multiplier({"crowd_bonus": 0.1}, {"crowd": 1}), 1.0)
	assert_almost(HitRiders.multiplier({"crowd_bonus": 0.1}, {"crowd": 30}), 1.4)
	assert_almost(HitRiders.multiplier({"far_bonus": 0.5}, {"distance": 40.0}), 1.0)
	assert_almost(HitRiders.multiplier({"far_bonus": 0.5}, {"distance": 900.0}), 1.5)
	assert_almost(HitRiders.multiplier({"held_bonus": 0.35}, {"held": true}), 1.35)
	assert_almost(HitRiders.multiplier({"execute": 0.6}, {"target_health": 0.5}), 1.0)
	assert_almost(HitRiders.multiplier({"execute": 0.6}, {"target_health": 0.2}), 1.6)


func test_behind_means_behind() -> void:
	assert_true(HitRiders.is_behind(Vector2.RIGHT, Vector2.RIGHT))
	assert_false(HitRiders.is_behind(Vector2.RIGHT, Vector2.LEFT))
	assert_false(HitRiders.is_behind(Vector2.RIGHT, Vector2.UP), "the side isn't the back")


func test_paper_damage_counts_every_hit() -> void:
	assert_almost(HitRiders.hits_share({}), 1.0)
	assert_almost(HitRiders.hits_share({"swings": 5, "swing_share": 0.3}), 1.5)
	assert_almost(HitRiders.hits_share({"swings": 5, "swing_share": 0.3, "finish": {"share": 0.8}}), 2.0)
	assert_almost(HitRiders.hits_share({"echo": {"share": 0.3}}), 1.3)
	assert_almost(HitRiders.hits_share({"pulses": [{"share": 0.5}, {"share": 0.5}, {"share": 0.5}]}), 1.5)
	assert_almost(HitRiders.hits_share({"beat": {"every": 1.0, "share": 0.5}, "duration": 10.0}), 5.0)
	assert_almost(HitRiders.hits_share({"collapse": {"share": 6.0}}), 7.0)
	assert_almost(HitRiders.hits_share({"hops": 5}), 5.0)


func test_every_class_has_a_top_skill_of_its_own() -> void:
	var seen: Array[StringName] = []
	for klass in GameContent.selectable_classes():
		assert_true(klass.skill_pool.size() >= 5, "%s has skills to grow into" % klass.id)
		for sub in Promotion.subclasses_of(klass.id):
			var top := GameContent.skill(sub.skill_pool.back())
			assert_true(not seen.has(top.id), "%s belongs to one subclass" % top.id)
			seen.append(top.id)
			assert_true(top.requires != &"", "%s stands at the top of its branch" % top.id)
			assert_true(top.breakpoints.has(3), "%s changes at rank 3" % top.id)


func test_new_tricks_are_kept_where_they_work() -> void:
	var nova := GameContent.skill(&"step_right_up").duplicate(true) as SkillDefinition
	nova.params["undying"] = true
	assert_true(not nova.validate().is_empty(), "only a buff keeps you alive")
	var drums := GameContent.skill(&"war_drums").duplicate(true) as SkillDefinition
	drums.params["beat"] = {"every": 0.05, "radius": 60.0}
	assert_true(not drums.validate().is_empty(), "a drum has a slowest beat")
	var rocks := GameContent.skill(&"rockslide").duplicate(true) as SkillDefinition
	rocks.params["sky"] = "piano"
	assert_true(not rocks.validate().is_empty(), "nobody has painted a piano")


func test_the_damage_line_counts_the_blows() -> void:
	assert_eq(HitRiders.damage_text({}, 16.2), "~16")
	assert_eq(HitRiders.damage_text({"swings": 5, "swing_share": 0.25}, 16.0), "5 x ~4")
	assert_eq(HitRiders.damage_text({"swings": 5, "swing_share": 0.25, "finish": {"share": 0.5}}, 16.0), "4 x ~4, then ~8")


## What Flurry is for: a crowd. Against one enemy it must still be worth the button.
func test_flurry_beats_standing_there_punching() -> void:
	var flurry := GameContent.skill(&"flurry")
	var p := flurry.params
	var time := float(p.swings) * (float(p.windup) + float(p.active) + float(p.recovery))
	var punches := 0.0
	var punch_time := 0.0
	for step: Dictionary in GameContent.skill(&"open_hand").params.combo:
		punches += float(step.damage)
		punch_time += float(step.windup) + float(step.active) + float(step.recovery)
	assert_true(flurry.damage * HitRiders.hits_share(p) / time >= punches / punch_time, "no worse than the main attack, even on one enemy")
	assert_true(float(p.pin) >= float(p.windup) + float(p.active) + float(p.recovery) + 0.05, "they stay pinned from one blow to the next")


func test_a_follow_up_carries_no_tricks() -> void:
	var spec := DamageSpec.new(40.0, 100.0)
	spec.riders = {"kindle": 1.0}
	spec.ambush_multiplier = 3.0
	assert_eq(spec.copy().riders, spec.riders)
	var late := spec.share(0.5)
	assert_almost(late.amount, 20.0)
	assert_true(late.riders.is_empty() and late.ambush_multiplier == 1.0, "or one kindled burst would light the next")
