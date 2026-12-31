extends TestCase
## Everybody who speaks has a painted portrait of their own (art/portrait_art.py; Matt, 2026-12-31: "Characters need
## to be visually distinct in their conversation mugshot"). Reads every story and campaign file, so a new character
## with a borrowed face, or none, fails here.

## Speakers who are dressed in the game: whoever is playing, or a retiree.
const DRESSED: Array[String] = ["contestant"]
const FULL := Vector2(84, 98)


func test_everybody_who_speaks_has_a_portrait_of_their_own() -> void:
	var owners := {}
	var seen := 0
	for said in _speakers():
		var id := CastPortrait.painted_id(said.entry)
		seen += 1
		assert_true(id != &"", "%s: %s has no painted portrait (art/portrait_art.py)" % [said.where, said.name])
		if id == &"":
			continue
		if not owners.has(id):
			owners[id] = said.name
		assert_eq(owners[id], said.name, "%s: %s borrows the face of %s" % [said.where, said.name, owners[id]])
	assert_true(seen > 200 and owners.size() >= 35, "%d lines, %d faces" % [seen, owners.size()])


func test_everybody_met_on_the_map_has_a_costume_of_their_own() -> void:
	var owners := {}
	var worn := {}
	for file in DirAccess.get_files_at("res://data/stories"):
		if file.ends_with(".json"):
			_costumes(JSON.parse_string(FileAccess.get_file_as_string("res://data/stories/" + file)), file, owners, worn)
	for file in DirAccess.get_files_at("res://data/campaign"):
		var path := "res://data/campaign/" + file.trim_suffix(".remap")
		if path.ends_with(".tres"):
			var map := load(path) as Resource
			_costumes([map.get("npc"), map.get("folk")], file, owners, worn)
	assert_true(owners.size() >= 14, "%d people" % owners.size())


func _costumes(value: Variant, where: String, owners: Dictionary, worn: Dictionary) -> void:
	if value is Dictionary:
		var who: Dictionary = value
		if who.has("label") and who.has("outfit") and str(who.get("sprite", "")) == "":
			var person := str(who.label).get_slice(",", 0)
			var outfit := str(who.outfit)
			assert_eq(owners.get(outfit, person), person, "%s: %s wears the clothes of %s" % [where, person, owners.get(outfit, "")])
			assert_eq(worn.get(person, outfit), outfit, "%s: %s changed clothes" % [where, person])
			owners[outfit] = person
			worn[person] = outfit
		for v: Variant in who.values():
			_costumes(v, where, owners, worn)
	elif value is Array:
		for v: Variant in value:
			_costumes(v, where, owners, worn)


func test_no_two_portraits_are_the_same_picture() -> void:
	var sheet := (load(PortraitArtMeta.PATH) as Texture2D).get_image()
	var pictures := {}
	for id: StringName in PortraitArtMeta.AT:
		var at := Rect2i(PortraitArtMeta.AT[id], PortraitArtMeta.SIZE)
		assert_true(Rect2i(Vector2i.ZERO, sheet.get_size()).encloses(at), "%s is on the sheet" % id)
		var data := hash(sheet.get_region(at).get_data())
		assert_false(pictures.has(data), "%s is not %s again" % [id, pictures.get(data, "")])
		pictures[data] = id
	assert_eq(Vector2(PortraitArtMeta.SIZE), StoryDialogue.PORTRAIT, "painted at the size the dialogue box shows, a pixel to a pixel")


func test_every_contestant_has_a_face_in_their_own_colours() -> void:
	var faces := {}
	for race: RaceDefinition in GameContent.races().values():
		for body in ContestantLook.BODY_TYPES:
			var who := ContestantLook.new()
			who.body_type = body
			who.skin = race.skin_color
			who.hair = race.hair_color
			who.ears = race.ears
			who.beard = race.beard
			who.jacket = Color("d04020")
			for shape: StringName in [&"bare", &"", &"brim", &"cone", &"dome"]:
				who.head = Color(0, 0, 0, 0) if shape == &"bare" else Color("40a0e0")
				who.head_shape = &"" if shape == &"bare" else shape
				var tex := CastPortrait.bust(who)
				assert_true(tex != null, "%s %s, %s" % [race.id, body, shape])
				if tex:
					faces[hash(tex.get_image().get_data())] = true
			var jacket := CastPortrait.tone(who.jacket, 3)
			assert_true(_has(CastPortrait.bust(who), jacket), "%s %s wears the jacket" % [race.id, body])
			assert_true(_has(CastPortrait.bust(who), CastPortrait.tone(who.skin, 4, true)), "%s %s has their own skin" % [race.id, body])
	assert_eq(faces.size(), 30, "each one looks like itself")


func test_small_portraits_keep_the_face() -> void:
	assert_eq(CastPortrait.crop(FULL), Rect2(Vector2.ZERO, FULL), "the dialogue box shows all of it")
	for side: Vector2 in [Vector2(42, 49), Vector2(36, 42), Vector2(32, 38)]:
		var part := CastPortrait.crop(side)
		assert_true(Rect2(Vector2.ZERO, FULL).encloses(part), "%s stays on the picture" % side)
		assert_true(part.encloses(Rect2(24, 20, 36, 40)), "%s shows the face" % side)


func _has(tex: Texture2D, color: Color) -> bool:
	var img := tex.get_image()
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if absf(c.r - color.r) + absf(c.g - color.g) + absf(c.b - color.b) < 0.02:
				return true
	return false


## [{where, name, entry}] for every cast member and every line of the campaign and the seasons.
func _speakers() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for file in DirAccess.get_files_at("res://data/stories"):
		if not file.ends_with(".json"):
			continue
		var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/stories/" + file))
		for season: Dictionary in raw.seasons:
			var cast := {}
			for c: Dictionary in season.cast:
				cast[c.name] = c
				_add(out, "%s season %d" % [file, int(season.season)], str(c.name), c)
			for line in _lines(season):
				_add(out, "%s season %d" % [file, int(season.season)], str(line.speaker), line if str(line.get("look", "")) != "" else cast.get(line.speaker, {}))
	for file in DirAccess.get_files_at("res://data/campaign"):
		var path := "res://data/campaign/" + file.trim_suffix(".remap")
		var raw: Variant = null
		if path.ends_with(".json"):
			raw = JSON.parse_string(FileAccess.get_file_as_string(path))
		elif path.ends_with(".tres"):
			var map := load(path) as Resource
			raw = []
			for p in map.get_property_list():
				if int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE:
					(raw as Array).append(map.get(str(p.name)))
		for line in _lines(raw):
			var ai := str(line.speaker) == str(StoryBook.SYSTEM_AI.name)
			_add(out, file, str(line.speaker), StoryBook.SYSTEM_AI if ai else line)
	return out


func _add(out: Array[Dictionary], where: String, named: String, entry: Dictionary) -> void:
	if str(entry.get("look", "")) not in DRESSED:
		out.append({"where": where, "name": named, "entry": entry})


func _lines(value: Variant) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if value is Dictionary:
		if (value as Dictionary).has("speaker") and (value as Dictionary).has("text"):
			out.append(value)
		for v: Variant in (value as Dictionary).values():
			out.append_array(_lines(v))
	elif value is Array:
		for v: Variant in value:
			out.append_array(_lines(v))
	return out
