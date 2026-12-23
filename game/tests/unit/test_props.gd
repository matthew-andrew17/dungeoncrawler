extends TestCase
## PropRules (how tough furniture is, what barrels do) and rooms arranged by hand (BiomeDefinition.themes `groups`).

const ARRANGED: Array[String] = ["hollowmere_manor", "ossuary_set", "kitchens", "grounds"]


func _biome(id: String) -> BiomeDefinition:
	return load("res://data/biomes/%s.tres" % id) as BiomeDefinition


func test_furniture_is_as_tough_as_it_looks() -> void:
	var urn := PropRules.health(&"dressing", &"o_urn", 1)
	var table := PropRules.health(&"dressing", &"m_table", 1)
	var tomb := PropRules.health(&"dressing", &"o_tomb", 1)
	assert_true(urn < table and table < tomb, "clay < wood < stone")
	assert_true(table >= 50.0, "a table takes a few blows")
	assert_true(PropRules.health(&"dressing", &"m_table", 6) > table * 1.8, "and keeps up with the contestants")
	assert_eq(PropRules.health(&"crate", &"", 6), 18.0, "crates stay quick: they're for opening")


func test_every_listed_sprite_exists() -> void:
	for skin: StringName in PropRules.SOFT_SKINS + PropRules.HARD_SKINS:
		assert_true(SpriteMeta.PROPS.has(skin), "%s is a sprite" % skin)
		assert_false(PropRules.SOFT_SKINS.has(skin) and PropRules.HARD_SKINS.has(skin), "%s is one or the other" % skin)
	for skin: StringName in PropRules.BARRELS:
		assert_true(SpriteMeta.PROPS.has(skin), "%s is a sprite" % skin)


func test_barrels_hurt_the_locals_more() -> void:
	for skin: StringName in PropRules.BARRELS:
		assert_true(PropRules.barrel_damage(skin, "pool_damage", 3, false) > PropRules.barrel_damage(skin, "pool_damage", 3, true), String(skin))
	assert_true(PropRules.barrel_damage(&"k_barrel", "blast_damage", 1, true) < 20.0, "a barrel isn't a death sentence on floor 1")


func test_sets_with_barrels_have_them() -> void:
	for id: String in ["sewers", "kitchens", "loading_docks"]:
		var found := 0
		for s in 6:
			for p: Dictionary in FloorGenerator.new(_biome(id)).generate(2, 50 + s).props:
				found += 1 if PropRules.is_barrel(p.get("skin", &"")) else 0
		assert_true(found >= 8, "%s: %d barrels on six floors" % [id, found])


func test_pieces_turn_with_their_room() -> void:
	var room := RoomPrefab.new()
	room.rows = ["1.", "2."]
	# The chair stands behind (up from) the table and looks at it: whatever way the room is turned, it still does.
	for i in 8:
		var turn: Array[bool] = [i & 1 == 1, i & 2 == 2, i & 4 == 4]
		var rows := room.transformed_rows(turn[0], turn[1], turn[2])
		var at := {}
		for y in rows.size():
			for x in rows[y].length():
				at[rows[y][x]] = Vector2i(x, y)
		var way := RoomPrefab.turned("m_chair:s", turn[0], turn[1], turn[2]).get_slice(":", 1)
		var looks: Vector2i = {"n": Vector2i.UP, "s": Vector2i.DOWN, "e": Vector2i.RIGHT, "w": Vector2i.LEFT}[way]
		assert_eq(at["1"] + looks, at["2"], "turned %s" % [turn])
	assert_eq(RoomPrefab.look_of("m_chair:w"), {"skin": &"m_chair_back", "flip": true, "faced": true})
	assert_eq(RoomPrefab.look_of("m_chair:e"), {"skin": &"m_chair", "flip": true, "faced": true})
	assert_true(RoomPrefab.entry_error("m_chair:up") != "", "there are four ways to look")


func test_gravemark_rooms_are_arranged() -> void:
	for id in ARRANGED:
		var b := _biome(id)
		for t in b.themes:
			assert_true(t.has("groups"), "%s: %s is arranged" % [id, t.id])
		var groups := 0
		for s in 6:
			var where := "%s seed %d" % [id, 700 + s]
			var plan := FloorGenerator.new(b).generate(2 + s % 2, 700 + s)
			assert_eq(plan.validate(), PackedStringArray(), where)
			groups += plan.arrangements.size()
			var stood := {}
			for p: Dictionary in plan.props:
				assert_false(stood.has(p.cell), "%s: two things on %s" % [where, p.cell])
				stood[p.cell] = true
			for pack in plan.packs:
				for e: Dictionary in pack.enemies:
					assert_false(stood.has(e.cell), "%s: a mob in the furniture at %s" % [where, e.cell])
					stood[e.cell] = true
		assert_true(groups >= 6, "%s: %d arranged groups on six floors" % [id, groups])


func test_chairs_look_at_something() -> void:
	for s in 8:
		var plan := FloorGenerator.new(_biome("hollowmere_manor")).generate(1 + s % 3, 40 + s)
		var solid := {}
		for p: Dictionary in plan.props:
			solid[p.cell] = p.get("skin", &"")
		for p: Dictionary in plan.props:
			var skin := String(p.get("skin", ""))
			if not skin.begins_with("m_chair"):
				continue
			var back := skin.ends_with("_back")
			var looks := (Vector2i.LEFT if p.flip else Vector2i.UP) if back else (Vector2i.RIGHT if p.flip else Vector2i.DOWN)
			var sees := false
			for k in range(1, 5):
				for side in range(-2, 3):
					sees = sees or String(solid.get(p.cell + looks * k + Vector2i(looks.y, looks.x) * side, "")) in ["m_table", "m_piano"]
			assert_true(sees, "seed %d: the chair at %s looks at a table or a piano" % [40 + s, p.cell])


func test_validator_rejects_bad_arrangements() -> void:
	var b := _biome("hollowmere_manor").duplicate() as BiomeDefinition
	for bad: Array in [
		[{"id": "t", "walls": ["12"], "groups": [["1"]], "dressing": {"1": "m_table", "2": "m_table"}}, "symmetrical"],
		[{"id": "t", "walls": [], "groups": [["111", "1.1", "111"]], "dressing": {"1": "m_table"}}, "shuts a bare cell in"],
		[{"id": "t", "walls": ["1"], "groups": [["1"]], "dressing": {"1": "m_table:q"}}, "looks no way"],
		[{"id": "t", "walls": ["1"], "groups": [["3"]], "dressing": {"1": "m_table"}}, "no entry"]]:
		b.themes = [bad[0]] as Array[Dictionary]
		assert_true("\n".join(b.validate()).contains(bad[1]), str(bad[1]))
