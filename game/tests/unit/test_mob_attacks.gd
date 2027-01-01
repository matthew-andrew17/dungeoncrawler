extends TestCase
## Mob attacks (review 2026-12-22): a set's mobs each fight their own way, pack leaders never share a main attack,
## and the planted routines (MeleePattern) hurt exactly where they say.


func _biomes() -> Array[BiomeDefinition]:
	var out: Array[BiomeDefinition] = []
	for file in DirAccess.get_files_at("res://data/biomes"):
		var b := load("res://data/biomes/" + file.trim_suffix(".remap")) as BiomeDefinition
		if b:
			out.append(b)
	return out


func test_no_two_mobs_of_a_set_attack_the_same_way() -> void:
	for biome in _biomes():
		var seen := {}
		for kind: StringName in biome.enemies:
			var def := biome.enemies[kind] as EnemyDefinition
			assert_false(seen.has(def.style()), "%s: %s and %s both %s" % [biome.id, def.id, seen.get(def.style(), ""), def.style()])
			seen[def.style()] = def.id


func test_every_pack_leader_has_its_own_attack() -> void:
	var seen := {}
	for biome in _biomes():
		var def := biome.enemies[&"supervisor"] as EnemyDefinition
		assert_false(seen.has(def.style()), "%s leads like %s (%s)" % [def.id, seen.get(def.style(), ""), def.style()])
		seen[def.style()] = def.id


func test_every_style_is_used_and_described() -> void:
	var used := {}
	for file in DirAccess.get_files_at("res://data/enemies"):
		var def := load("res://data/enemies/" + file.trim_suffix(".remap")) as EnemyDefinition
		if def and def.behavior != &"boss":
			used[def.style()] = true
			used[def.alt_style] = true
			assert_true(def.attack_text().length() > 10, "%s: the bestiary says how it fights" % def.id)
	for style: StringName in EnemyDefinition.MELEE_STYLES + EnemyDefinition.RANGED_STYLES:
		assert_true(used.has(style), "some mob uses %s" % style)
		assert_true(EnemyDefinition.STYLE_TEXT.has(style), "%s has a bestiary line" % style)


## The Bureau's 13 mobs shipped without their attack styles: the files ended in a bare `slam` (or
## `puddlepool_slow = 0.35`) where `attack_style = &"slam"` should have been. Godot drops both without a word,
## so everything there lunged or lobbed.
func test_data_files_only_set_properties_that_exist() -> void:
	var checked := 0
	var dirs: Array[String] = ["res://data"]
	while not dirs.is_empty():
		var dir: String = dirs.pop_back()
		for sub in DirAccess.get_directories_at(dir):
			dirs.append(dir + "/" + sub)
		for file in DirAccess.get_files_at(dir):
			if not file.ends_with(".tres"):
				continue
			var path := dir + "/" + file
			var known := {}
			for p in load(path).get_property_list():
				known[p.name] = true
			var text := FileAccess.get_file_as_string(path)
			var start := text.find("\n[resource]")
			if start < 0:
				continue
			checked += 1
			var bare := RegEx.create_from_string("(?m)^[A-Za-z_]\\w*$").search(_without_strings(text.substr(start)))
			assert_true(bare == null, "%s has a stray line: %s" % [path, bare.get_string() if bare else ""])
			var re := RegEx.create_from_string("(?m)^([A-Za-z_]\\w*) = ")
			for m in re.search_all(_without_strings(text.substr(start))):
				assert_true(known.has(m.get_string(1)), "%s sets '%s', which doesn't exist" % [path, m.get_string(1)])
	assert_true(checked > 200, "checked the data (%d files)" % checked)


## Multi-line strings can hold anything, "x = " included.
func _without_strings(text: String) -> String:
	return RegEx.create_from_string("\"(?:[^\"\\\\]|\\\\.)*\"").sub(text, "\"\"", true)


func test_an_attack_style_is_required() -> void:
	var def := (load("res://data/enemies/paper_golem.tres") as EnemyDefinition).duplicate() as EnemyDefinition
	assert_eq(def.validate(), PackedStringArray(), "valid as shipped")
	def.attack_style = &""
	assert_true(" ".join(def.validate()).contains("say how it attacks"), "no style is an error, not a lunge")
	def.attack_style = &"slam"
	def.alt_style = &"slam"
	assert_true(" ".join(def.validate()).contains("alt_style"), "the other attack has to be another one")


func _beat(style: StringName, i: int) -> Dictionary:
	return MeleePattern.beats(style)[i]


func test_routines_hurt_where_they_are_drawn() -> void:
	var aim := Vector2.RIGHT
	assert_true(MeleePattern.hits(_beat(&"backswing", 0), aim, Vector2(30, 0)), "in front, first")
	assert_false(MeleePattern.hits(_beat(&"backswing", 0), aim, Vector2(-30, 0)), "behind is fine, at first")
	assert_true(MeleePattern.hits(_beat(&"backswing", 1), aim, Vector2(-30, 0)), "then behind")
	assert_false(MeleePattern.hits(_beat(&"snip", 0), aim, Vector2(20, 24)), "beside the shears")
	assert_true(MeleePattern.hits(_beat(&"snip", 0), aim, Vector2(70, 5)), "at the tip of the shears")
	var gap := Vector2.from_angle(PI / 4.0) * 45.0
	assert_false(MeleePattern.hits(_beat(&"lash", 0), aim, gap), "between the tapes")
	assert_true(MeleePattern.hits(_beat(&"lash", 1), aim, gap), "not for long")
	assert_true(MeleePattern.hits(_beat(&"quake", 0), aim, Vector2(0, 20)), "close is bad first")
	assert_false(MeleePattern.hits(_beat(&"quake", 1), aim, Vector2(0, 20)), "and safe second")
	assert_true(MeleePattern.hits(_beat(&"quake", 1), aim, Vector2(0, 45)), "when further out isn't")


func test_the_farm_routines() -> void:
	var aim := Vector2.RIGHT
	for i in 3:
		assert_true(MeleePattern.hits(_beat(&"reap", i), aim, Vector2(30, 0)), "every swing covers the middle")
		assert_false(MeleePattern.hits(_beat(&"reap", i), aim, Vector2(-25, 0)), "never behind")
	assert_false(MeleePattern.hits(_beat(&"stakes", 0), aim, Vector2(70, 0)), "between the lines is fine, at first")
	assert_true(MeleePattern.hits(_beat(&"stakes", 1), aim, Vector2(70, 0)), "then it's the whole plot")
	assert_false(MeleePattern.hits(_beat(&"stakes", 1), aim, Vector2.from_angle(0.7) * 70.0), "outside it isn't")
	assert_true(MeleePattern.hits(_beat(&"roots", 2), aim, Vector2.from_angle(0.6) * 66.0), "roots go three ways")
	assert_false(MeleePattern.hits(_beat(&"roots", 2), aim, Vector2.from_angle(0.3) * 66.0), "with room between the rows")


## Every mob moves the way it attacks: its sheet has a coil, a blow and an opening for each style it uses.
func test_every_mob_has_the_motions_of_its_attacks() -> void:
	for file in DirAccess.get_files_at("res://data/enemies"):
		var def := load("res://data/enemies/" + file.trim_suffix(".remap")) as EnemyDefinition
		if def == null or def.behavior == &"boss":
			continue
		var anims: Dictionary = SpriteMeta.SHEETS[def.sprite].anims
		for anim: String in ["windup", "attack", "recover"]:
			assert_true(anims.has(anim), "%s: no %s" % [def.id, anim])
			assert_true(def.alt_style == &"" or anims.has(anim + "_alt"), "%s: no %s for its %s" % [def.id, anim, def.alt_style])


func test_routines_leave_time_to_move() -> void:
	for style: StringName in MeleePattern.BEATS:
		var last := -1.0
		assert_true(MeleePattern.REACH.has(style), "%s has a reach" % style)
		assert_true(float(MeleePattern.REACH[style]) <= MeleePattern.extent(style), "%s can reach who it swings at" % style)
		for b: Dictionary in MeleePattern.beats(style):
			assert_true(float(b.at) > last, "%s: beats in order" % style)
			# A beat that hits somewhere the one before didn't needs time to read; a crack running outward doesn't.
			assert_true(last < 0.0 or style in [&"fissure", &"roots"] or float(b.at) - last >= 0.4, "%s: time to react" % style)
			last = float(b.at)
			var toward := Vector2(10, 4)
			assert_true(float(MeleePattern.zone(b, Vector2.RIGHT, toward).radius) > 0.0, "%s tells the bots" % style)


## A beat that walks in on you (`step`) says how close it gets (`out`): without it the swing broke in the middle of a fight.
func test_a_beat_that_steps_in_knows_where_to_stop() -> void:
	for style: StringName in MeleePattern.BEATS:
		for beat: Dictionary in MeleePattern.BEATS[style]:
			assert_true(not beat.has("step") or beat.has("out"), "%s: a step needs an out" % style)
