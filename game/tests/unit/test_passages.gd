extends TestCase
## What looks like a way through is one: a contestant's body fits between any two walkable cells that touch, on
## every set and campaign map (PassageCheck), and a river's banks are proper walkways.

const SEEDS := 3


func _check(plan: FloorPlan, biome: BiomeDefinition, label: String) -> void:
	var map := ArenaMap.new()
	var walls := Node2D.new()
	map.build(walls, plan.rows, biome)
	var stuck := PassageCheck.new(map).blocked_pairs()
	assert_true(stuck.is_empty(), "%s: a body doesn't fit between %s" % [label, stuck.slice(0, 3)])
	map.free()
	walls.free()


func test_no_set_has_a_path_too_thin_to_walk() -> void:
	for file in DirAccess.get_files_at("res://data/biomes"):
		if not file.ends_with(".tres"):
			continue
		var biome := load("res://data/biomes/" + file) as BiomeDefinition
		# The Sewers had the most of them: between a river and a rounded wall.
		for s in SEEDS * (4 if biome.rivers > 0 else 1):
			_check(FloorGenerator.new(biome).generate(1 + s % 5, 100 + s), biome, "%s seed %d" % [biome.id, 100 + s])


func test_no_campaign_map_has_a_path_too_thin_to_walk() -> void:
	for file in DirAccess.get_files_at("res://data/campaign"):
		if file.ends_with(".tres"):
			var m := load("res://data/campaign/" + file) as CampaignMap
			_check(m.to_plan(), load("res://data/biomes/%s.tres" % m.biome) as BiomeDefinition, String(m.id))


## The check itself: a pillar rounded into a one-cell gap beside a pit is caught, a two-cell gap isn't.
func test_the_check_sees_a_pinch() -> void:
	var map := ArenaMap.new()
	var walls := Node2D.new()
	map.build(walls, ["#######", "#.....#", "#..~..#", "#.....#", "#######"])
	var open := PassageCheck.new(map)
	assert_true(open.can_pass(Vector2i(2, 2), Vector2i(2, 3)), "one full cell between a pit and a wall is enough")
	var crowded := PassageCheck.new(map, [Vector2i(1, 2)] as Array[Vector2i], 14.0)
	assert_false(crowded.can_pass(Vector2i(2, 2), Vector2i(2, 3)), "not with something fat standing in it")
	map.free()
	walls.free()


func test_river_banks_are_walkways() -> void:
	var biome := load("res://data/biomes/sewers.tres") as BiomeDefinition
	for s in 30:
		var plan := FloorGenerator.new(biome).generate(2 + s % 4, 9000 + s)
		var lay := plan.layout()
		var props := {}
		for p in plan.props:
			props[p.cell] = true
		for r: Dictionary in plan.rivers:
			var flow: Vector2i = r.flow
			var side := Vector2i(flow.y, flow.x)
			var water := {}
			for c: Vector2i in r.cells:
				water[c] = true
			for c: Vector2i in r.cells:
				for out: Vector2i in [side, -side]:
					if water.has(c + out):
						continue
					for k in range(1, FloorGenerator.RIVER_BANK + 1):
						assert_true(lay.is_walkable(c + out * k), "seed %d: the bank at %s is %d wide" % [9000 + s, c + out, FloorGenerator.RIVER_BANK])
					assert_false(props.has(c + out), "seed %d: nothing stands on the walkway at %s" % [9000 + s, c + out])
				# Only a bridge interrupts the water: no dry notch that looks like a way over.
				var ahead := c + flow
				if lay.is_walkable(ahead) and not water.has(ahead):
					var bend := water.has(ahead + side) or water.has(ahead - side)
					var bridge := plan.bridges.any(func(b: Dictionary) -> bool: return (b.cells as Array).has(ahead))
					assert_true(bend or bridge, "seed %d: the river stops for nothing at %s" % [9000 + s, ahead])


func test_rails_keep_clear_of_traps_and_bridges() -> void:
	var biome := load("res://data/biomes/sewers.tres") as BiomeDefinition
	var rails := 0
	for s in 20:
		var plan := FloorGenerator.new(biome).generate(2 + s % 4, 9000 + s)
		var busy := {}
		for p in plan.props:
			busy[p.cell] = true
		for b: Dictionary in plan.bridges:
			for c: Vector2i in b.cells:
				busy[c] = true
		for h: Dictionary in plan.hazards:
			if str(h.look) != "skip":
				continue
			rails += 1
			var along := ((h.b as Vector2i) - (h.a as Vector2i)).sign()
			var c: Vector2i = h.a
			while c != h.b + along:
				assert_false(busy.has(c), "seed %d: the rail at %s runs over something" % [9000 + s, c])
				c += along
	assert_true(rails >= 15, "the sewers still have their skips (%d on 20 floors)" % rails)
