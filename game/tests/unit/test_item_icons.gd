extends TestCase
## Every item base and Celebrity unique has a painted icon in the sheet (art/item_art.py -> ItemArtMeta).


func _ids(dir_path: String) -> Array[String]:
	var out: Array[String] = []
	for f in DirAccess.get_files_at(dir_path):
		if f.ends_with(".tres"):
			out.append(f.get_basename())
	return out


func test_every_base_and_unique_has_an_icon() -> void:
	var ids: Array[String] = _ids("res://data/items/bases")
	ids.append_array(_ids("res://data/items/uniques"))
	assert_true(ids.size() > 50, "found the item data")
	for id in ids:
		assert_true(ItemArtMeta.RECTS.has(StringName(id)), "icon for %s" % id)


func test_rects_lie_inside_the_sheet() -> void:
	var img := Image.load_from_file(ProjectSettings.globalize_path(ItemArtMeta.PATH))
	assert_true(img != null, "sheet loads")
	if img == null:
		return
	var bounds := Rect2i(Vector2i.ZERO, img.get_size())
	for id in ItemArtMeta.RECTS:
		var r: Rect2i = ItemArtMeta.RECTS[id]
		assert_true(bounds.encloses(r), "%s inside the sheet" % id)
		assert_eq(r.size, Vector2i(ItemArtMeta.SIZE, ItemArtMeta.SIZE), "%s size" % id)
