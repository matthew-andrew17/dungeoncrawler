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
