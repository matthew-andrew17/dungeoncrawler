extends TestCase
## The Casting Call: every class has its own painted logo (art/class_art.py -> ClassArtMeta) and a full card
## for the stage (Casting).


func _classes() -> Array:
	var out: Array = []
	for base: ClassDefinition in GameContent.selectable_classes():
		out.append(base)
		out.append_array(SkillTree.subclasses_of(base.id))
	return out


func test_class_logos() -> void:
	var img := Image.load_from_file(ProjectSettings.globalize_path(ClassArtMeta.PATH))
	assert_true(img != null, "the logo sheet loads")
	if img == null:
		return
	var seen := {}
	assert_true(_classes().size() >= 24, "found the classes")
	for c: ClassDefinition in _classes():
		assert_true(ClassArtMeta.RECTS.has(c.id), "a logo for %s" % c.id)
		if not ClassArtMeta.RECTS.has(c.id):
			continue
		var r: Rect2i = ClassArtMeta.RECTS[c.id]
		assert_eq(r.size, Vector2i(ClassArtMeta.SIZE, ClassArtMeta.SIZE), "%s size" % c.id)
		assert_true(Rect2i(Vector2i.ZERO, img.get_size()).encloses(r), "%s inside the sheet" % c.id)
		var key := img.get_region(r).get_data().hex_encode().md5_text()
		assert_false(seen.has(key), "%s has a logo of its own" % c.id)
		seen[key] = true


func test_cards_say_what_a_class_does() -> void:
	for c: ClassDefinition in _classes():
		var card := Casting.subclass_card(c) if c.is_subclass() else Casting.base_card(c)
		assert_eq(card.logo, c.id)
		assert_true(str(card.pitch) != "" and str(card.tag) != "", "%s: a pitch and a tag" % c.id)
		assert_true((card.kit as Array).size() >= 3, "%s: attack, dodge and a skill" % c.id)
		for row: Dictionary in card.kit:
			assert_true(GameContent.skill(row.skill) != null, "%s: '%s' is a skill" % [c.id, row.skill])
			assert_true(CardArt.EMBLEMS.has(str(row.icon).to_lower()), "%s: an icon for %s" % [c.id, row.icon])
		if c.is_subclass():
			assert_false((card.good as PackedStringArray).is_empty(), "%s: its bonus" % c.id)
			assert_false((card.bad as PackedStringArray).is_empty(), "%s: its downside is on the sheet" % c.id)
		else:
			assert_eq((card.paths as Array).size(), 3, "%s: where it promotes to" % c.id)


func test_traits_add_the_bonus_and_the_growth() -> void:
	var c := ClassDefinition.new()
	c.might = 3
	c.might_growth = 0.5
	assert_eq(int(Casting.traits(c)[0].value), 7, "3 now and 4.5 more by level 10")


func test_first_sentence() -> void:
	assert_eq(Casting.first_sentence("One. Two."), "One.")
	assert_eq(Casting.first_sentence("Up to 0.5 more, always"), "Up to 0.5 more, always")
