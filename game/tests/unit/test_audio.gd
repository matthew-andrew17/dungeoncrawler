extends TestCase
## The sound data: every cue has its file, every set and every show has its own music.


func test_sound_bank_is_valid() -> void:
	assert_eq(SoundBank.validate(), PackedStringArray())


func test_every_set_has_its_own_music() -> void:
	var seen := {}
	for path: String in DirAccess.get_files_at("res://data/biomes"):
		if not path.ends_with(".tres"):
			continue
		var biome := load("res://data/biomes/" + path) as BiomeDefinition
		assert_true(SoundBank.has_music(biome.music), "%s has music" % biome.id)
		assert_false(seen.has(biome.music), "%s shares its music with %s" % [biome.id, seen.get(biome.music, "")])
		seen[biome.music] = biome.id


func test_every_show_has_its_own_boss_music() -> void:
	var seen := {}
	for path: String in DirAccess.get_files_at("res://data/orgs"):
		if not path.ends_with(".tres"):
			continue
		var org := load("res://data/orgs/" + path) as OrgDefinition
		assert_true(SoundBank.has_music(org.boss_music), "%s has boss music" % org.id)
		assert_false(seen.has(org.boss_music), "%s has its own boss music" % org.id)
		seen[org.boss_music] = true


func test_title_sting_outlasts_its_landing() -> void:
	# The title track starts under the sting's last hit, so the file has to ring on past it.
	var sting := load(SoundBank.sfx_path(&"title_sting")) as AudioStream
	assert_true(sting.get_length() > SoundBank.TITLE_STING_LENGTH, "the sting rings over the title track's start")
	var bed := load(SoundBank.sfx_path(&"cold_open")) as AudioStream
	assert_true(absf(bed.get_length() - 7.0) < 0.05, "the cold open's sound is as long as the scene (ColdOpen.REVEAL)")


func test_missing_music_is_reported() -> void:
	assert_false(SoundBank.has_music(&""))
	assert_false(SoundBank.has_music(&"no_such_track"))


func test_every_trim_names_a_real_track() -> void:
	for track: StringName in SoundBank.MUSIC_DB:
		assert_true(SoundBank.has_music(track), "%s is a track" % track)
	assert_eq(SoundBank.music_db(&"sewers"), 0.0)


func test_every_look_has_a_sound() -> void:
	# A new look (AttackLook, EnemyDefinition, ShotArt) needs a row in AttackSounds.
	_same_keys(AttackSounds.SWINGS, AttackLook.KINDS.keys(), "swing")
	_same_keys(AttackSounds.AURAS, AttackLook.AURAS, "aura")
	_same_keys(AttackSounds.WAKES, AttackLook.WAKES, "wake")
	_same_keys(AttackSounds.STRIKES, MobFx.STRIKES.keys(), "strike")
	var used := {}
	for path in DirAccess.get_files_at("res://data/enemies"):
		var def := load("res://data/enemies/" + path) as EnemyDefinition
		if def.shot != &"":
			assert_true(AttackSounds.SHOTS.has(def.shot), "%s: a sound for throwing a %s" % [def.id, def.shot])
		for style: StringName in [def.style(), def.alt_style]:
			if style == &"" or def.behavior == &"boss":
				continue
			for beat in 2:
				for cue in AttackSounds.mob(def, style, beat):
					used[cue] = true
			assert_false(not style in AttackSounds.LEAPS and AttackSounds.mob(def, style)[0] in [&"enemy_swing", &"enemy_shot"], "%s's %s is its own sound" % [def.id, style])
	assert_true(used.size() > 25, "mobs sound different from each other (%d sounds)" % used.size())


func test_no_two_swings_sound_alike() -> void:
	var seen := {}
	for fx: StringName in AttackSounds.SWINGS:
		var cue: StringName = AttackSounds.SWINGS[fx]
		assert_false(seen.has(cue), "%s and %s share %s" % [fx, seen.get(cue, ""), cue])
		seen[cue] = fx


func test_every_attack_cue_exists_and_is_used() -> void:
	var used := {&"": true}
	for table: Dictionary in [AttackSounds.SWINGS, AttackSounds.AURAS, AttackSounds.WAKES, AttackSounds.STYLES, AttackSounds.DELIVERIES,
			AttackSounds.SKILLS, AttackSounds.STRIKES, AttackSounds.MOVES, AttackSounds.SHOTS, AttackSounds.SHOT_STYLES, AttackSounds.BOSS_MOVES]:
		for key: StringName in table:
			used[table[key]] = true
	for row: Array in AttackSounds.TAGS:
		used[row[1]] = true
	for path in DirAccess.get_files_at("res://data/skills"):
		used[AttackSounds.skill(load("res://data/skills/" + path) as SkillDefinition)] = true
	for cue: StringName in [&"mob_slam", &"mob_chain", &"mob_dig"]:
		used[cue] = true
	# Every boss's routine brings cues of its own, and shares none.
	for id: StringName in BossSignature.KINDS:
		var source := FileAccess.get_file_as_string("%s/%s.gd" % [BossSignature.DIR, BossSignature.KINDS[id]])
		var own := 0
		for cue: StringName in SoundBank.CUES:
			if String(cue).begins_with("sig_") and source.contains('&"%s"' % cue):
				assert_false(used.has(cue), "%s is only %s's" % [cue, id])
				used[cue] = true
				own += 1
		assert_true(own > 0, "%s has a sound of its own" % id)
	used.erase(&"")
	for cue: StringName in used:
		assert_true(SoundBank.CUES.has(cue), "%s is a cue" % cue)
	for cue: StringName in SoundBank.CUES:
		for family: String in ["swing_", "cast_", "aura_", "dodge_", "mob_", "shot_", "sig_"]:
			if String(cue).begins_with(family):
				assert_true(used.has(cue), "something makes the sound %s" % cue)


func test_skills_sound_like_what_they_are() -> void:
	assert_eq(AttackSounds.skill(null), &"cast")
	for row: Array in [["fireball", &"cast"], ["quake", &"cast_stone"], ["volley", &"bow"], ["throwing_knives", &"throw_knife"], ["grenade", &"throw"],
			["bear_trap", &"set_trap"], ["trash_panda", &"call_beasts"], ["blink", &"dodge_arcane"], ["war_cry", &"aura_roar"], ["cleave", &""]]:
		assert_eq(AttackSounds.skill(load("res://data/skills/%s.tres" % row[0]) as SkillDefinition), row[1], row[0])
	assert_eq(AttackSounds.swing(load("res://data/skills/cleave.tres") as SkillDefinition), &"swing_cleave")


func test_campaign_music() -> void:
	for id: String in ["camp", "vask_lab"]:
		var map := load("res://data/campaign/%s.tres" % id) as CampaignMap
		assert_true(SoundBank.has_music(map.music), "%s has its own music" % id)


func _same_keys(table: Dictionary, looks: Array, what: String) -> void:
	for look: StringName in looks:
		assert_true(table.has(look), "%s %s has a sound" % [what, look])
	assert_eq(table.size(), looks.size(), "no %s sounds for looks that are gone" % what)


func test_repeated_cues_have_several_takes() -> void:
	for cue: StringName in [&"hit", &"swing", &"enemy_die"]:
		assert_true(SoundBank.takes(cue) > 1, "%s has more than one take" % cue)
	assert_eq(SoundBank.takes(&"level_up"), 1)
	assert_eq(SoundBank.sfx_path(&"hit"), "res://assets/audio/sfx/hit.wav")
	assert_eq(SoundBank.sfx_path(&"hit", 2), "res://assets/audio/sfx/hit_2.wav")
