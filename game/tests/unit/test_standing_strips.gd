extends TestCase
## StandingStrips: a wide picture (a roof, a gate) cut into upright strips that sort one by one.


func _area(pts: PackedVector2Array) -> float:
	var sum := 0.0
	for i in pts.size():
		sum += pts[i].cross(pts[(i + 1) % pts.size()])
	return absf(sum) * 0.5


func test_cuts_add_up_to_the_whole() -> void:
	var face := PackedVector2Array([Vector2(-37, 4), Vector2(21, 33), Vector2(21, -6), Vector2(-20, -30)])
	var uvs := PackedVector2Array([Vector2(0, 0), Vector2(4, 0), Vector2(4, 2), Vector2(0, 2)])
	var total := 0.0
	for x in range(-48, 48, 16):
		var cut := StandingStrips.clip(face, uvs, x, x + 16)
		assert_eq((cut[0] as PackedVector2Array).size(), (cut[1] as PackedVector2Array).size(), "every corner keeps its uv")
		for p: Vector2 in cut[0]:
			assert_true(p.x >= x - 0.01 and p.x <= x + 16.01, "nothing sticks out of its strip")
		total += _area(cut[0])
	assert_true(absf(total - _area(face)) < 0.1, "and nothing goes missing")


func test_a_strip_stands_where_its_wall_does() -> void:
	# A wall running down to the right: whoever stands in front of its left half is above its right half's foot.
	var strips := StandingStrips.new().setup(0.0, 64.0, func(x: float) -> float: return x * 0.5, func(_s: Node2D) -> void: pass)
	assert_eq(strips.get_child_count(), 4)
	assert_true(strips.y_sort_enabled)
	for i in 4:
		assert_eq((strips.get_child(i) as Node2D).position, Vector2(i * 16.0, i * 8.0 + 0.5))
	strips.free()
