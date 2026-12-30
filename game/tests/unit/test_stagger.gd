extends TestCase
## Stagger: which hits knock which enemies off their stride (Matt, 2026-12-30: many, not all, by the attack's power).


func _enemy(id: String) -> EnemyDefinition:
	return load("res://data/enemies/%s.tres" % id) as EnemyDefinition


func _time(id: String, shove: float, damage: float, leads: bool = false) -> float:
	var def := _enemy(id)
	return Stagger.seconds(Stagger.power(shove, damage, def.max_health, false), Stagger.poise(def, leads))


func test_power_decides_who_reels() -> void:
	assert_true(_time("pipe_rat", 40.0, 12.0) > 0.0, "an arrow staggers a rat")
	assert_eq(_time("unpaid_intern", 40.0, 6.0), 0.0, "but not a grown intern")
	assert_true(_time("unpaid_intern", 90.0, 10.0) > 0.0, "a sword swing does")
	assert_eq(_time("ogre_cook", 90.0, 10.0), 0.0, "and the ogre doesn't notice that")
	assert_true(_time("ogre_cook", 320.0, 28.0) > 0.0, "a big finishing blow it notices")


func test_harder_hits_last_longer_but_never_long() -> void:
	assert_true(_time("unpaid_intern", 300.0, 20.0) > _time("unpaid_intern", 90.0, 10.0), "power buys time")
	assert_true(_time("wasp", 2000.0, 9.0) <= Stagger.TIME_MAX, "up to a point")


func test_bosses_never_reel_and_leaders_stand_firmer() -> void:
	assert_eq(_time("regional_manager", 5000.0, 400.0), 0.0)
	assert_true(Stagger.poise(_enemy("shift_supervisor"), true) > Stagger.poise(_enemy("shift_supervisor")))


func test_classes_and_attack_types_stagger_differently() -> void:
	var monk := GameContent.get_class_def(&"monk").stagger_force()
	for c in GameContent.selectable_classes():
		assert_true(c.id == &"monk" or c.stagger_force() < monk, "nobody staggers like the Monk (%s)" % c.id)
	assert_true(GameContent.get_class_def(&"rogue").stagger_force() < 0.8, "daggers don't")
	assert_eq(GameContent.get_class_def(&"cutpurse").stagger_force(), GameContent.get_class_def(&"rogue").stagger_force(), "a subclass takes after its base")
	assert_true(Stagger.force_of(1.0, &"blunt", {}) > Stagger.force_of(1.0, &"physical", {}), "a hammer beats a blade")


func test_skill_cards_say_so() -> void:
	assert_true(GameContent.skill(&"palm_strike").summary(1).contains("knockback"))
	assert_true(GameContent.skill(&"headshot").summary(1).contains("stagger"))
	assert_false(GameContent.skill(&"shiv").summary(1).contains("stagger"))
	assert_eq(Stagger.rating({}, &"fire"), "", "a pool of fire shoves nobody")
	assert_true(_enemy("ogre_cook").attack_text().contains("throw you back"))


func test_small_ones_fly_further() -> void:
	assert_true(Stagger.shove_taken(_enemy("pipe_rat")) > Stagger.shove_taken(_enemy("unpaid_intern")))
	assert_true(Stagger.shove_taken(_enemy("ogre_cook")) < Stagger.shove_taken(_enemy("unpaid_intern")))
