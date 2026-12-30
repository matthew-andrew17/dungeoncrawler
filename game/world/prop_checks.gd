class_name PropChecks
extends Node
## `--scenario=props` (playtest 2026-12-23: "I can just walk through furniture"): in an empty boss arena, a
## contestant really walks into a table, rolls at it and blinks past it, the widest mob walks between two of them,
## and both kinds of barrel do what PropRules.BARRELS says, to everybody. A dropped potion goes on the belt.

const WALK := 60

var runner: ScenarioRunner
var pc: PlayerCharacter
var map: ArenaMap
var world: Node2D
var center := Vector2i.ZERO
var hands := AttackChecks.Hands.new()


func run(p_runner: ScenarioRunner, p_pc: PlayerCharacter, p_map: ArenaMap, p_world: Node2D, p_center: Vector2i) -> void:
	runner = p_runner
	pc = p_pc
	map = p_map
	world = p_world
	center = p_center
	pc.input.source = PlayerInput.Source.BOT
	pc.input.bot = hands
	await _solid()
	await _wide_mob()
	await _tough()
	await _toxic()
	await _brandy()
	await _potion()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().physics_frame


func _clear() -> void:
	hands.move = Vector2.ZERO
	hands.press = {}
	for group: String in ["enemies", "breakables", "hazards"]:
		for node in get_tree().get_nodes_in_group(group):
			if node is Breakable:
				map.set_cell_blocked((node as Breakable).cell, false)
			if not node is FallingRig:
				node.queue_free()
	for node in world.get_children() + SkillZone.ground_layer(world).get_children():
		if node is SkillZone or node is BarrelBurst:
			node.queue_free()
	await _frames(20)
	pc.health.set_current(pc.health.max_health)


func _stand(cell: Vector2i, skin: StringName) -> Breakable:
	var prop := Breakable.new().setup(Breakable.DRESSING, cell, map, world, skin)
	world.add_child(prop)
	return prop


func _hit(prop: Breakable, amount: int, type: StringName = &"physical") -> void:
	var blow := DamageResult.new()
	blow.amount = amount
	blow.damage_type = type
	prop.health.apply_damage(blow)


func _solid() -> void:
	for skin: StringName in [&"m_table", &"o_urn", &"k_barrel"]:
		await _clear()
		var table := _stand(center, skin)
		var way := Vector2(2, 1).normalized()
		pc.global_position = table.global_position - way * 34.0
		await _frames(2)
		hands.move = way
		# Round it is fine (you slide off its edge), through it isn't.
		var nearest := 99.0
		for i in WALK:
			await _frames(1)
			nearest = minf(nearest, pc.global_position.distance_to(table.global_position))
		runner._expect(nearest > 7.0 and nearest < 20.0, "nobody walks through a %s (got within %.1f px)" % [skin, nearest])
	# A roll doesn't go through either, and a blink goes past, never into.
	await _clear()
	var table := _stand(center, &"m_table")
	pc.global_position = table.global_position + Vector2(-26, 0)
	await _frames(2)
	hands.aim = Vector2.RIGHT
	hands.move = Vector2.RIGHT
	hands.press = {"dodge_pressed": true}
	await _frames(2)
	hands.press = {}
	hands.move = Vector2.ZERO
	await _frames(40)
	runner._expect(pc.global_position.x < table.global_position.x, "a roll stops at a table")
	for reach: float in [26.0, 60.0]:
		pc.global_position = table.global_position + Vector2(-26, 0)
		await _frames(2)
		pc._dodge_dir = Vector2.RIGHT
		pc._dodge_def = pc.dodge_def()
		pc._dodge_params = pc.dodge_params()
		pc._blink(reach)
		runner._expect(not pc._in_furniture(pc.global_position), "a %d px blink doesn't end inside a table" % roundi(reach))
		runner._expect((pc.global_position.x > table.global_position.x) == (reach > 40.0), "a %d px blink ends on the right side" % roundi(reach))
	# Coming down on one (a leap ends anywhere) shoves you off it.
	pc.global_position = table.global_position + Vector2(2, 1)
	await _frames(30)
	runner._expect(not pc._in_furniture(pc.global_position), "whoever lands on a table slides off it")


## Two long tables with a one-cell gap: the widest walking mob gets through to you, like you do.
func _wide_mob() -> void:
	for skin: StringName in [&"m_table", &"g_statue"]:
		await _clear()
		for i in range(-3, 4):
			if i != 0:
				_stand(center + Vector2i(i, 0), skin)
		var def := (load("res://data/enemies/ogre_cook.tres") as EnemyDefinition).duplicate() as EnemyDefinition
		def.damage = 0.0
		pc.global_position = map.cell_to_world(center + Vector2i(0, 3))
		var ogre := EnemyFactory.create(def, world, map, map.cell_to_world(center + Vector2i(0, -3)))
		world.add_child(ogre)
		await _frames(2)
		ogre.alert(false)
		var through := false
		for i in 360:
			await _frames(1)
			if is_instance_valid(ogre) and map.world_to_cell(ogre.global_position).y > center.y:
				through = true
				break
		runner._expect(through, "a wide mob gets through a one-cell gap between %ss" % skin)
		pc.global_position = map.cell_to_world(center + Vector2i(0, 3))
		var way := map.cell_to_world(center) - pc.global_position
		if is_instance_valid(ogre):
			ogre.queue_free()
		await _frames(2)
		hands.move = way.normalized()
		await _frames(WALK)
		runner._expect(map.world_to_cell(pc.global_position).y < center.y, "so does a contestant, between %ss" % skin)


func _tough() -> void:
	await _clear()
	var table := _stand(center, &"m_table")
	var urn := _stand(center + Vector2i(2, 0), &"o_urn")
	await _frames(2)
	_hit(table, 25)
	_hit(urn, 25)
	await _frames(3)
	runner._expect(is_instance_valid(table) and table.health.is_alive(), "a table takes more than one blow")
	runner._expect(not is_instance_valid(urn), "an urn doesn't")


func _foe(cell: Vector2i) -> EnemyBase:
	var def := (load("res://data/enemies/unpaid_intern.tres") as EnemyDefinition).duplicate() as EnemyDefinition
	def.max_health = 5000.0
	def.damage = 0.0
	var foe := EnemyFactory.create(def, world, map, map.cell_to_world(cell))
	world.add_child(foe)
	foe.apply_status({"root_time": 30.0})
	return foe


func _toxic() -> void:
	await _clear()
	var drum := _stand(center, &"w_barrel")
	var foe := _foe(center + Vector2i(1, 0))
	pc.global_position = map.cell_to_world(center + Vector2i(0, 1))
	await _frames(3)
	_hit(drum, 50)
	await _frames(12)
	runner._expect(not is_instance_valid(drum), "a toxic drum bursts at once")
	runner._expect(pc.health.current == pc.health.max_health, "a burst drum gives you a beat to step out")
	await _frames(90)
	runner._expect(foe.health.current < foe.health.max_health, "a burst drum hurts the locals")
	runner._expect(pc.health.current < pc.health.max_health, "and anyone else standing in it")
	runner._expect(foe.is_slowed(), "and it's slow going")


func _brandy() -> void:
	await _clear()
	var barrel := _stand(center, &"k_barrel")
	var next := _stand(center + Vector2i(1, 0), &"k_barrel")
	var foe := _foe(center + Vector2i(0, 1))
	pc.global_position = map.cell_to_world(center + Vector2i(-1, 0))
	await _frames(3)
	_hit(barrel, 50)
	await _frames(10)
	runner._expect(is_instance_valid(barrel) and barrel.is_telegraphing(), "a brandy barrel burns down a fuse first")
	runner._expect(foe.health.current == foe.health.max_health, "nothing is hurt while it does")
	pc.global_position = map.cell_to_world(center + Vector2i(-4, 0))
	await _frames(100)
	runner._expect(not is_instance_valid(barrel), "then it goes up")
	runner._expect(foe.health.current < foe.health.max_health, "and takes the locals with it")
	runner._expect(pc.health.current == pc.health.max_health, "but not whoever walked away")
	runner._expect(not is_instance_valid(next), "one barrel sets off the next")
	await _clear()
	barrel = _stand(center, &"k_barrel")
	pc.global_position = map.cell_to_world(center + Vector2i(1, 0))
	await _frames(3)
	_hit(barrel, 50, &"fire")
	await _frames(40)
	runner._expect(pc.health.current < pc.health.max_health, "a flame doesn't wait for the fuse, and it burns contestants too")


## A dropped potion lands on the belt, waits on the floor while the belt has no room for it, and heals over time.
func _potion() -> void:
	await _clear()
	pc.belt.clear()
	while pc.belt.add(&"heal_1"):
		pass
	var most := pc.belt.count()
	LootDropper.drop_potion(world, pc.global_position, &"heal_1")
	await _frames(90)
	var waiting := world.get_children().filter(func(n: Node) -> bool: return n is Pickup and (n as Pickup).kind == Pickup.POTION)
	runner._expect(pc.belt.count() == most and waiting.size() == 1, "a potion waits on the floor while the belt is full")
	pc.belt.clear()
	await _frames(90)
	runner._expect(pc.belt.next(0) == &"heal_1" and pc.belt.count() == 1, "and goes on the belt once there is room (%d)" % pc.belt.count())
	pc.health.set_current(1)
	runner._expect(pc.drink(0) and pc.belt.count() == 0, "a found potion can be drunk")
	await _frames(60)
	var halfway := pc.health.current
	await _frames(150)
	var whole := 1 + ceili(pc.health.max_health * Potions.share(&"heal_1"))
	runner._expect(halfway > 1 and halfway < whole and absi(pc.health.current - whole) <= 1,
		"it heals over a few seconds (%d, then %d of %d)" % [halfway, pc.health.current, whole])
	pc.belt.add(&"rejuv_2")
	pc.mana.current = 0.0
	runner._expect(pc.drink(2) and pc.health.current == pc.health.max_health and pc.mana.ratio() >= 1.0, "a full rejuvenation potion fills both at once")
	pc.belt.add(&"heal_1")
	runner._expect(not pc.drink(0) and pc.belt.count() == 1, "a potion that would do nothing stays on the belt")
	pc.belt.clear()
	pc.belt.add(&"heal_1")
	var gear := InventoryPanel.new().setup(pc)
	runner.add_child(gear)
	gear.act({"kind": "belt", "key": 0})
	await _frames(3)
	gear.act({"kind": "belt", "key": 3})
	await _frames(3)
	runner._expect(pc.belt.next(0) == &"" and pc.belt.next(3) == &"heal_1", "the Gear page moves a column to another button")
	gear.queue_free()
	pc.belt.clear()
