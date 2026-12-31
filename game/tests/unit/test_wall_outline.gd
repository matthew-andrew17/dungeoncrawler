extends TestCase
## WallOutline: free-form wall shapes from the cell grid.


## A grid from ASCII rows: '.' open, '#' closed, 'D' open but pinned (a door).
func _grid(rows: Array) -> Dictionary:
	var open := {}
	var pinned := {}
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if row[x] != "#":
				open[Vector2i(x, y)] = true
			if row[x] == "D":
				pinned[Vector2i(x, y)] = true
	return {"w": (rows[0] as String).length(), "h": rows.size(), "open": open, "pinned": pinned}


func _outline(rows: Array, salt: int = 0) -> WallOutline:
	var g := _grid(rows)
	var open: Dictionary = g.open
	var pinned: Dictionary = g.pinned
	return WallOutline.new(g.w, g.h, func(c: Vector2i) -> bool: return open.has(c),
		func(c: Vector2i) -> bool: return pinned.has(c), salt)


## Every open cell's centre stays open and clear of the outline; every closed one stays closed.
func _assert_cells_keep_their_side(rows: Array, outline: WallOutline, label: String) -> void:
	var g := _grid(rows)
	var open: Dictionary = g.open
	for y in int(g.h):
		for x in int(g.w):
			var c := Vector2i(x, y)
			var p := Vector2(c)
			if open.has(c):
				assert_true(outline.is_open_at(p), "%s: %s stays open" % [label, c])
				assert_true(outline.distance_at(p) >= WallOutline.OPEN_MARGIN - 0.001, "%s: %s keeps its margin" % [label, c])
			else:
				assert_false(outline.is_open_at(p), "%s: %s stays a wall" % [label, c])


func test_a_room_is_one_rounded_loop() -> void:
	var rows := ["##########", "#........#", "#........#", "#........#", "#........#", "##########"]
	var o := _outline(rows)
	assert_eq(o.loops.size(), 1)
	assert_true(o.areas[0] > 0.0, "an open region's loop has positive area")
	# 8 x 4 = 32 cells, less a little at each rounded corner.
	assert_true(o.areas[0] < 32.0 and o.areas[0] > 30.5, "corners are rounded off: area %f" % o.areas[0])
	assert_true(o.loops[0].size() > 12, "rounding adds points")
	_assert_cells_keep_their_side(rows, o, "room")


func test_a_pillar_is_a_hole() -> void:
	var rows := ["########", "#......#", "#......#", "#..##..#", "#..##..#", "#......#", "#......#", "########"]
	var o := _outline(rows)
	assert_eq(o.loops.size(), 2)
	var holes := 0
	for a in o.areas:
		if a < 0.0:
			holes += 1
	assert_eq(holes, 1, "the pillar's loop winds the other way")
	_assert_cells_keep_their_side(rows, o, "pillar")


## The loop has a straight stretch at least min_length long with the given slope (dy / dx).
func _assert_slope(o: WallOutline, slope: float, min_length: float, label: String) -> void:
	var want := Vector2(1.0, slope).normalized()
	var best := 0.0
	var loop := o.loops[0]
	for i in loop.size():
		var d := loop[(i + 1) % loop.size()] - loop[i]
		if absf(absf(d.normalized().dot(want)) - 1.0) < 0.0005:
			best = maxf(best, d.length())
	assert_true(best >= min_length, "%s: a straight %s slope %.2f long (want %.2f)" % [label, slope, best, min_length])

func test_staircases_become_slopes_at_their_own_angle() -> void:
	# 1:1 (45 degrees).
	var rows := ["##############", "#.....########", "#......#######", "#.......######", "#........#####",
		"#.........####", "#..........###", "#...........##", "##############"]
	_assert_slope(_outline(rows), 1.0, 5.0, "1:1")
	_assert_cells_keep_their_side(rows, _outline(rows), "1:1")
	# 2:1, two cells across for each one down.
	rows = ["################", "#....###########", "#......#########", "#........#######", "#..........#####",
		"#............###", "#..............#", "################"]
	_assert_slope(_outline(rows), 0.5, 6.0, "2:1")
	_assert_cells_keep_their_side(rows, _outline(rows), "2:1")
	# 1:3, one across for every three down.
	rows = ["#########", "#..######", "#..######", "#..######", "#...#####", "#...#####", "#...#####",
		"#....####", "#....####", "#....####", "#########"]
	_assert_slope(_outline(rows), 3.0, 2.0, "1:3")
	_assert_cells_keep_their_side(rows, _outline(rows), "1:3")


## Opening doors re-cuts only what they touch (ArenaMap.open_cells), and it must come to what a whole new cut gives.
func test_opening_doors_cuts_the_same_walls_as_starting_over() -> void:
	var opened := 0
	for file in DirAccess.get_files_at("res://data/campaign"):
		if not file.ends_with(".tres"):
			continue
		var m := load("res://data/campaign/" + file) as CampaignMap
		opened += _check_opening(m.to_plan().rows, load("res://data/biomes/%s.tres" % m.biome) as BiomeDefinition, String(m.id))
	for id: String in ["hollowmere_manor", "sewers", "grounds"]:
		var biome := load("res://data/biomes/%s.tres" % id) as BiomeDefinition
		for s in 4:
			opened += _check_opening(FloorGenerator.new(biome).generate(2 + s % 3, 40 + s), biome, "%s seed %d" % [id, 40 + s])
	WallOutline.round_scale = 1.0  # The outdoor maps leave theirs behind.
	assert_true(opened > 10, "only %d doors and cracked walls tried" % opened)


func _check_opening(rows_or_plan: Variant, biome: BiomeDefinition, label: String) -> int:
	var rows: PackedStringArray = (rows_or_plan as FloorPlan).rows if rows_or_plan is FloorPlan else rows_or_plan
	var doors: Array[Array] = []
	var seen := {}
	for y in rows.size():
		for x in rows[y].length():
			var c := Vector2i(x, y)
			if rows[y][x] != "%" or seen.has(c):
				continue
			var door: Array[Vector2i] = []
			var todo: Array[Vector2i] = [c]
			while not todo.is_empty():
				var at: Vector2i = todo.pop_back()
				if seen.has(at) or rows[at.y][at.x] != "%":
					continue
				seen[at] = true
				door.append(at)
				todo.append_array([at + Vector2i.LEFT, at + Vector2i.RIGHT, at + Vector2i.UP, at + Vector2i.DOWN])
			doors.append(door)
	if doors.is_empty():
		return 0
	var map := ArenaMap.new()
	var walls := Node2D.new()
	map.build(walls, rows, biome)
	for door: Array[Vector2i] in doors:
		map.open_cells(door)
		var quick := [map.smooth_walls.outline, map.collision_outline]
		var pieces := _painted(map)
		map.smooth_walls.rebuild(map._is_pinned, map._salt)
		map._rebuild_collision()
		var whole := [map.smooth_walls.outline, map.collision_outline]
		for i in 2:
			assert_true(quick[i].loops == whole[i].loops, "%s: door at %s, %s" % [label, door[0], ["what is drawn", "what is solid"][i]])
			assert_true(quick[i].areas == whole[i].areas)
		assert_true(pieces == _painted(map), "%s: door at %s, painted pieces" % [label, door[0]])
	map.free()
	walls.free()
	return doors.size()


## Cell -> the polygons of the wall piece standing on it.
func _painted(map: ArenaMap) -> Dictionary:
	var out := {}
	for cell: Vector2i in map.smooth_walls._pieces:
		var piece: SmoothWalls.Piece = map.smooth_walls._pieces[cell]
		out[cell] = [piece.position, piece.polys, piece.colors]
	return out


func test_pinned_cells_keep_square_corners() -> void:
	var rows := ["#########", "#.......#", "#.......#", "####D####", "#.......#", "#.......#", "#########"]
	var o := _outline(rows)
	assert_eq(o.loops.size(), 1, "the door joins the two rooms")
	for corner: Vector2 in [Vector2(3.5, 2.5), Vector2(4.5, 2.5), Vector2(3.5, 3.5), Vector2(4.5, 3.5)]:
		assert_true(o.loops[0].has(corner), "door corner %s stays put" % corner)
	_assert_cells_keep_their_side(rows, o, "door")


func test_cells_keep_their_side_on_rough_grids() -> void:
	var rng := RandomNumberGenerator.new()
	for s in 12:
		rng.seed = s
		var rows := []
		for y in 18:
			var row := ""
			for x in 18:
				var edge := x == 0 or y == 0 or x == 17 or y == 17
				row += "#" if edge or rng.randf() < 0.3 else "."
			rows.append(row)
		_assert_cells_keep_their_side(rows, _outline(rows, s), "seed %d" % s)


func test_solid_pieces_cover_the_closed_side() -> void:
	var rows := ["##########", "#.....####", "#......###", "#.......##", "#........#", "##########"]
	var o := _outline(rows)
	assert_almost(_area(o.solid_piece(Vector2i(0, 3))), 1.0, 0.001, "a plain wall is whole")
	assert_almost(_area(o.solid_piece(Vector2i(3, 3))), 0.0, 0.001, "open floor has none")
	var step := _area(o.solid_piece(Vector2i(6, 1)))
	assert_true(step > 0.2 and step < 0.9, "a wall on the slope is cut: %f" % step)
	# Pieces of one cell and its open neighbour on the slope add up to whole cells' worth of wall.
	var total := 0.0
	for y in 6:
		for x in 10:
			total += _area(o.solid_piece(Vector2i(x, y)))
	assert_almost(total, 60.0 - o.areas[0], 0.01, "pieces tile the closed area")


func _area(pieces: Array[PackedVector2Array]) -> float:
	var a := 0.0
	for p in pieces:
		a += WallOutline.polygon_area(p)
	return a
