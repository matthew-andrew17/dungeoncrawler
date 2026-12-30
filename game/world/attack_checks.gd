class_name AttackChecks
extends Node
## `--scenario=attacks` (player attack review 2026-12-22): a contestant of every class and subclass, in an empty
## boss arena with stand-in enemies, really uses every attack and damaging skill they have; then each trick that
## sets one attack apart (HitRiders and friends) is checked for doing what its description says.

const CASTER_GAP := 60.0
const MELEE_GAP := 20.0

## Presses what it's told, through the same intents as a person or a bot.
class Hands extends BotBrain:
	var press := {}
	var aim := Vector2.RIGHT
	var reach := 60.0
	var move := Vector2.ZERO

	func think(_player: Node2D, _delta: float, out: Dictionary) -> void:
		out.aim = aim
		out.aim_distance = reach
		out.move = move
		for key: String in press:
			out[key] = press[key]

var runner: ScenarioRunner
var pc: PlayerCharacter
var map: ArenaMap
var center := Vector2.ZERO
var hands := Hands.new()
var dealt := {}
var checked := 0


func run(p_runner: ScenarioRunner, p_pc: PlayerCharacter, p_map: ArenaMap, p_center: Vector2) -> void:
	runner = p_runner
	pc = p_pc
	map = p_map
	center = p_center
	pc.input.source = PlayerInput.Source.BOT
	pc.input.bot = hands
	EventBus.damage_dealt.connect(_on_damage)
	for base in GameContent.selectable_classes():
		await _kit(base.id, &"")
		for sub in Promotion.subclasses_of(base.id):
			await _kit(base.id, sub.id)
	await _tricks()
	EventBus.damage_dealt.disconnect(_on_damage)
	print("[attacks] %d attacks used" % checked)


func _on_damage(target: Node, result: DamageResult, _source: Node) -> void:
	dealt[target] = int(dealt.get(target, 0)) + result.amount


func hurt(e: Node) -> int:
	return int(dealt.get(e, 0))


func become(base: StringName, sub: StringName) -> void:
	pc.build = CharacterBuild.create(GameContent.DEFAULT_RACE)
	pc.build.set_class(base)
	if sub != &"":
		pc.build.promote(sub)
	pc.refresh_build()
	# The checks compare one blow with another: a lucky roll would make the weaker one look better.
	pc.stats.set_base(StatBlock.CRIT_CHANCE, -9.0)


func _kit(base: StringName, sub: StringName) -> void:
	become(base, sub)
	var def := pc.build.class_def()
	var basic := GameContent.skill(pc.build.basic_attack())
	await clear()
	var foe := await dummy(MELEE_GAP if basic.delivery == &"melee_combo" else CASTER_GAP)
	await attack(1.6)
	runner._expect(hurt(foe) > 0, "%s: %s lands" % [def.id, basic.id])
	checked += 1
	for id in def.skill_pool:
		var skill := GameContent.skill(id)
		if skill.damage <= 0.0 or skill.delivery in [&"remote_view", &"trap"]:
			continue
		await clear()
		var near := skill.delivery in [&"strike", &"nova"]
		# A leap hurts whoever it comes down on.
		foe = await dummy(float(skill.params.distance) if skill.params.has("leap") else (MELEE_GAP if near else 45.0))
		await cast(id, 1, 45.0)
		await wait(2.5 if skill.delivery == &"summon" else 1.5)
		runner._expect(hurt(foe) > 0, "%s: %s hurts someone" % [def.id, id])
		checked += 1


# --- Staging -----------------------------------------------------------------------------------------

func wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		pc.health.heal(9999)
		await get_tree().physics_frame


func clear() -> void:
	hands.press = {}
	hands.move = Vector2.ZERO
	hands.aim = Vector2.RIGHT
	for node in get_tree().get_nodes_in_group("enemies") + get_tree().get_nodes_in_group("allies") + get_tree().get_nodes_in_group("corpses"):
		node.queue_free()
	for node in pc.world.get_children() + SkillZone.ground_layer(pc.world).get_children():
		if node is SkillZone or node is SkillProjectile or node is SkillBeat or node is LobbedProjectile or node is FlameNova:
			node.queue_free()
	pc.global_position = center
	pc.reset_physics_interpolation()
	pc.facing = Vector2.RIGHT
	pc.call("_set_state", PlayerCharacter.State.IDLE)
	pc.dodge_cooldown = 0.0
	pc.cooldowns.clear()
	pc.health.set_max(pc.health.max_health, true)
	dealt.clear()
	await wait(0.1)


## A stunned stand-in that can't die, `gap` in front (or off to a side), facing you unless told otherwise.
func dummy(gap: float, side: float = 0.0, looks: Vector2 = Vector2.LEFT, id: String = "kobold_dockhand") -> EnemyBase:
	var e := EnemyFactory.create(load("res://data/enemies/%s.tres" % id) as EnemyDefinition, pc.world, map, center + Vector2(gap, side))
	pc.world.add_child(e)
	e.health.set_max(5000, true)
	e.fog_visibility = 1.0
	e.alert(false)
	e.apply_status({"stun_time": 60.0})
	# Out of the ambush window, so what lands is the plain hit.
	e.set("_aware_for", 900.0)
	e.facing = looks
	await get_tree().physics_frame
	return e


func attack(seconds: float) -> void:
	hands.press = {"attack": true}
	await wait(seconds)
	hands.press = {}
	await wait(0.6)


func cast(id: StringName, rank: int = 1, reach: float = 60.0) -> void:
	pc.build.skills[id] = rank
	pc.build.slots[0] = id
	pc.mana.set_max(500.0)
	pc.mana.fill()
	hands.reach = reach
	hands.press = {"skill_1": true}
	await wait(0.05)
	hands.press = {}
	await wait(0.05)


func dodge() -> void:
	hands.press = {"dodge": true}
	await wait(0.03)
	hands.press = {}


# --- What makes each one different ----------------------------------------------------------------------

func _tricks() -> void:
	await _melee_tricks()
	await _dash_tricks()
	await _shot_tricks()
	await _ring_tricks()
	await _odds_and_ends()
	await _biome_weapons()


## Every biome weapon in the hands of the class it's for: it lands, and what sets it apart happens.
func _biome_weapons() -> void:
	for base: ItemBaseDefinition in GameContent.item_bases().values():
		if not base.is_local():
			continue
		_arm(base.id)
		await clear()
		var ranged := GameContent.skill(base.basic_attack).delivery == &"projectile"
		var foe := await dummy(CASTER_GAP if ranged else MELEE_GAP)
		await attack(0.5)
		runner._expect(hurt(foe) > 0, "%s lands" % base.id)
		if base.trick.has("burn_dps"):
			runner._expect(foe.is_burning(), "%s sets them alight" % base.id)
		if base.trick.has("bleed_dps"):
			runner._expect(foe.is_bleeding(), "%s leaves them bleeding" % base.id)
		if base.trick.has("slow"):
			runner._expect(foe.is_slowed(), "%s slows them" % base.id)
		checked += 1
	_arm(&"golden_plunger")
	await clear()
	var foe := await dummy(28.0)
	var from := foe.global_position.x
	await attack(0.3)
	runner._expect(foe.global_position.x < from - 1.0, "the plunger pulls (%.1f px)" % (foe.global_position.x - from))
	for id: StringName in [&"cargo_hooks", &"dinner_gong"]:
		_arm(id)
		await clear()
		foe = await dummy(24.0)
		from = foe.global_position.x
		await attack(0.3)
		runner._expect(foe.global_position.x < from - 1.0, "%s pulls (%.1f px)" % [id, foe.global_position.x - from])
	_arm(&"wasp_staff")
	await clear()
	await dummy(50.0)
	var aside := await dummy(82.0, 22.0)
	await attack(0.1)
	await wait(0.6)
	runner._expect(hurt(aside) > 0, "the wasps get whoever is behind")
	_arm(&"rubber_band_bow")
	await clear()
	await dummy(50.0)
	aside = await dummy(80.0, 45.0)
	hands.press = {"attack": true}
	await wait(1.2)
	hands.press = {}
	await wait(1.0)
	runner._expect(hurt(aside) > 0, "a rubber band jumps on to a second")
	_arm(&"rat_traps")
	await clear()
	foe = await dummy(18.0)
	hands.press = {"attack": true}
	var held := false
	for i in 90:
		await get_tree().physics_frame
		held = held or foe.is_rooted()
	hands.press = {}
	runner._expect(held, "the fourth hit with the rat traps holds them")
	# What it's made of: the same blow, on wood and on flesh.
	_arm(&"hex_key")
	var riders := HitRiders.from_params(pc.build.weapon_trick())
	await clear()
	foe = await dummy(20.0, 0.0, Vector2.LEFT, "pallet_golem")
	runner._expect(HitRiders.multiplier(riders, HitEffects.situation(pc, foe)) > 1.3, "the hex key takes wood apart")
	# Only the main attack has the trick.
	var nova := SkillCaster.make_spec(pc, GameContent.skill(&"backstab"), {"damage": 10.0}, 10.0)
	runner._expect(nova.riders.is_empty(), "skills don't borrow the weapon's trick")


func _arm(weapon: StringName) -> void:
	var base := GameContent.item_bases()[weapon] as ItemBaseDefinition
	become(base.class_affinity[0], &"")
	pc.build.equipment[&"weapon"] = LootRoller.make_basic(base)
	pc.refresh_build()
	pc.mana.fill()


func _melee_tricks() -> void:
	# Duelist: a thrust runs through the line and leaves the bystander alone.
	become(&"fighter", &"duelist")
	await clear()
	var first := await dummy(20.0)
	var second := await dummy(40.0)
	var beside := await dummy(14.0, 28.0)
	await attack(0.2)
	runner._expect(hurt(first) > 0 and hurt(second) > 0, "a thrust runs through everyone in line")
	runner._expect(hurt(beside) == 0, "a thrust leaves whoever is beside it alone")
	# Riposte: the blow does nothing, and is answered harder than an idle thrust.
	await clear()
	var foe := await dummy(20.0)
	await cast(&"riposte")
	await wait(0.8)
	var idle := hurt(foe)
	await clear()
	foe = await dummy(-20.0)
	await cast(&"riposte")
	var blow := DamageSpec.new(30.0)
	blow.source = foe
	var fist := Hitbox.new()
	fist.setup(Faction.ENEMY, 5.0)
	fist.spec = blow
	var before := pc.health.current
	runner._expect(Combat.apply_hit(fist, pc.hurtbox) == null and pc.health.current == before, "a riposte turns the blow aside")
	fist.free()
	await wait(0.8)
	runner._expect(hurt(foe) > idle * 1.8, "and answers it, wherever it came from (%d against %d)" % [hurt(foe), idle])
	# Berserker: nearly dead hits harder.
	become(&"fighter", &"berserker")
	await clear()
	var whole := HitRiders.multiplier({"wounded": 0.6}, HitEffects.situation(pc, await dummy(20.0)))
	pc.health.set_current(1)
	var hurting := HitRiders.multiplier({"wounded": 0.6}, HitEffects.situation(pc, await dummy(20.0)))
	runner._expect(whole < 1.05 and hurting > 1.5, "the Berserker hits harder with less left (x%.2f, x%.2f)" % [whole, hurting])
	# Acrobat: the flip takes you back out.
	become(&"rogue", &"acrobat")
	await clear()
	await dummy(20.0)
	var far := 0.0
	hands.press = {"attack": true}
	for i in 60:
		await get_tree().physics_frame
		if pc.call("_is_spin_step"):
			far = maxf(far, center.x + 12.0 - pc.global_position.x)
	hands.press = {}
	runner._expect(far > 5.0, "the flip carries you away from them (%.0f px)" % far)
	# Shadow: in the back.
	become(&"rogue", &"shadow")
	await clear()
	foe = await dummy(18.0)
	await attack(0.1)
	var front := hurt(foe)
	await clear()
	foe = await dummy(18.0, 0.0, Vector2.RIGHT)
	await attack(0.1)
	runner._expect(hurt(foe) > front, "a shiv in the back is worse (%d against %d)" % [hurt(foe), front])
	# Cutpurse: three coins and the pockets are empty.
	become(&"rogue", &"cutpurse")
	await clear()
	foe = await dummy(18.0)
	for i in 6:
		foe.global_position = pc.global_position + Vector2(18.0, 0.0)
		await attack(0.6)
	runner._expect(foe.times_picked == HitRiders.PICKS_MAX, "pockets run out (%d picked)" % foe.times_picked)
	# Pressure Point: the fifth point sets them off.
	become(&"monk", &"pressure_point")
	await clear()
	foe = await dummy(16.0)
	var most := 0
	var stuck := false
	hands.press = {"attack": true}
	for i in 90:
		await get_tree().physics_frame
		most = maxi(most, foe.pressure())
		stuck = stuck or foe.is_rooted()
	hands.press = {}
	runner._expect(most == HitRiders.PRESSURE_FULL - 1 and stuck, "five pressure points burst (saw %d)" % most)
	# Bard: the chord is heard after it's felt.
	become(&"bard", &"")
	await clear()
	foe = await dummy(18.0)
	await attack(0.15)
	runner._expect(_count_novas() > 0 or hurt(foe) > 10, "a power chord echoes")
	# Warcaller: every beat that lands rallies.
	become(&"bard", &"warcaller")
	await clear()
	await dummy(18.0)
	await attack(0.4)
	runner._expect(pc.has_buff(&"battle_drum"), "a drumbeat rallies the party")
	# Iron Body: half a swing in, nothing moves you.
	become(&"monk", &"iron_body")
	await clear()
	hands.press = {"attack": true}
	await wait(0.1)
	hands.press = {}
	pc.apply_knockback(Vector2(-400, 0))
	runner._expect(pc.get("_knockback") == Vector2.ZERO and pc.guard_multiplier() < 0.7, "an iron fist doesn't budge")
	# Monk: the wall behind the enemy.
	become(&"monk", &"")
	await _against_wall(&"palm_strike")


func _count_novas() -> int:
	return pc.world.get_children().filter(func(n: Node) -> bool: return n is FlameNova).size()


## Stands someone right before a wall and shoves them at it.
func _against_wall(id: StringName) -> void:
	await clear()
	for i in 32:
		var dir := Vector2.from_angle(TAU * i / 32.0)
		var space := pc.get_world_2d().direct_space_state
		var hit := space.intersect_ray(PhysicsRayQueryParameters2D.create(center, center + dir * 600.0, Layers.WORLD))
		if hit.is_empty() or (hit.normal as Vector2).dot(-dir) < 0.8:
			continue
		pc.global_position = (hit.position as Vector2) - dir * 44.0
		var foe := await dummy(0.0)
		foe.global_position = (hit.position as Vector2) - dir * 22.0
		await wait(0.1)
		foe.set("_stun_time", 0.02)
		hands.aim = dir
		var hits := [0]
		var count := func(target: Node, _r: DamageResult, _s: Node) -> void:
			if target == foe:
				hits[0] += 1
		EventBus.damage_dealt.connect(count)
		await cast(id)
		await wait(0.7)
		EventBus.damage_dealt.disconnect(count)
		runner._expect(hits[0] == 2, "%s: the wall hits them too (%d hits)" % [id, hits[0]])
		return
	runner._fail("no wall to shove anyone into")


func _dash_tricks() -> void:
	become(&"fighter", &"")
	await clear()
	var foe := await dummy(30.0)
	var from := foe.global_position.x
	await cast(&"dramatic_entrance")
	await wait(0.6)
	runner._expect(foe.global_position.x - from > 60.0, "a dramatic entrance takes them along (%.0f px)" % (foe.global_position.x - from))
	become(&"bard", &"")
	await clear()
	var under := await dummy(50.0)
	var landing := await dummy(112.0)
	await cast(&"stage_dive")
	await wait(0.6)
	runner._expect(hurt(landing) > 0 and hurt(under) == 0, "a stage dive goes over the front row")
	become(&"monk", &"")
	await clear()
	foe = await dummy(45.0)
	var behind := await dummy(80.0)
	await cast(&"flying_kick")
	await wait(0.6)
	runner._expect(pc.global_position.x < center.x + 60.0, "a flying kick ends in the first thing it hits")
	runner._expect(hurt(behind) > 0, "who then flies into the next one")
	become(&"rogue", &"acrobat")
	await clear()
	await cast(&"roll_through")
	await wait(0.4)
	runner._expect(pc.can_cast(GameContent.skill(&"roll_through")), "the way back is free")
	hands.move = Vector2.LEFT
	await cast(&"roll_through")
	await wait(0.4)
	hands.move = Vector2.ZERO
	runner._expect(pc.global_position.distance_to(center) < 40.0 and not pc.can_cast(GameContent.skill(&"roll_through")), "but only once")
	become(&"fighter", &"duelist")
	await clear()
	await dummy(30.0)
	await dummy(60.0)
	await cast(&"nimble_step")
	await wait(0.3)
	runner._expect(pc.cooldown_left(&"nimble_step") < 2.2, "bodies passed are time off the next lunge")
	become(&"rogue", &"shadow")
	await clear()
	foe = await dummy(70.0)
	await cast(&"shadow_step")
	await wait(0.3)
	runner._expect(pc.global_position.x > foe.global_position.x and hurt(foe) > 0, "a shadow step comes out behind them")


func _shot_tricks() -> void:
	become(&"pyromancer", &"necromancer")
	await clear()
	await dummy(50.0)
	var aside := await dummy(80.0, 45.0)
	await attack(0.1)
	await wait(0.6)
	runner._expect(hurt(aside) > 0, "a grave bolt goes looking for a second")
	become(&"pyromancer", &"geomancer")
	await clear()
	await dummy(50.0)
	aside = await dummy(82.0, 22.0)
	await attack(0.1)
	await wait(0.6)
	runner._expect(hurt(aside) > 0, "a stone shard splinters into whoever is behind")
	become(&"pyromancer", &"pyromancer_fire")
	await clear()
	var foe := await dummy(50.0)
	aside = await dummy(50.0, 16.0)
	foe.apply_status({"burn_dps": 0.1, "burn_time": 9.0})
	await attack(0.1)
	await wait(0.5)
	runner._expect(hurt(aside) > 0, "a fire bolt sets off someone already burning")
	become(&"bard", &"lorekeeper")
	await clear()
	foe = await dummy(50.0)
	var hits := [0]
	var count := func(target: Node, _r: DamageResult, _s: Node) -> void:
		if target == foe:
			hits[0] += 1
	EventBus.damage_dealt.connect(count)
	hands.press = {"attack": true}
	await wait(0.05)
	hands.press = {}
	await wait(2.2)
	EventBus.damage_dealt.disconnect(count)
	runner._expect(hits[0] == 2, "a citation is cited twice (%d)" % hits[0])
	become(&"hunter", &"sniper")
	await clear()
	foe = await dummy(30.0)
	var near := HitRiders.multiplier({"far_bonus": 0.5}, HitEffects.situation(pc, foe))
	foe.global_position.x = center.x + 230.0
	runner._expect(near < 1.01 and HitRiders.multiplier({"far_bonus": 0.5}, HitEffects.situation(pc, foe)) > 1.4, "a long draw likes a long way")
	become(&"hunter", &"beastmaster")
	await clear()
	foe = await dummy(60.0)
	await attack(0.3)
	await wait(0.3)
	runner._expect(foe.is_marked(), "a pack shot marks the prey")
	become(&"hunter", &"poacher")
	await clear()
	foe = await dummy(60.0)
	await cast(&"toxic_quiver")
	await wait(0.2)
	await attack(0.3)
	await wait(0.2)
	runner._expect(float(foe.get("_bleed_dps")) > 5.0, "arrows out of a toxic quiver carry the poison")
	become(&"bard", &"")
	await clear()
	await cast(&"crescendo")
	var sizes: Array[float] = []
	for i in 40:
		await get_tree().physics_frame
		for node in pc.world.get_children():
			if node is SkillProjectile and not sizes.has((node as SkillProjectile).radius):
				sizes.append((node as SkillProjectile).radius)
	runner._expect(sizes.size() == 3 and sizes[2] > sizes[0] * 1.5, "a crescendo grows note by note (%s)" % [sizes])


func _ring_tricks() -> void:
	become(&"pyromancer", &"geomancer")
	await clear()
	var far := await dummy(58.0)
	await cast(&"quake")
	await wait(0.4)
	runner._expect(hurt(far) == 0, "the first shock is a short one")
	await wait(1.2)
	runner._expect(hurt(far) > 0, "the aftershocks reach further")
	await clear()
	var line := [await dummy(30.0), await dummy(75.0), await dummy(120.0)]
	await cast(&"stone_spikes")
	await wait(1.0)
	for e: EnemyBase in line:
		runner._expect(hurt(e) > 0, "spikes come up all along the row")
	become(&"pyromancer", &"")
	await clear()
	var near := await dummy(70.0)
	var pulled := await dummy(96.0)
	var from := pulled.global_position.x
	await cast(&"arcane_orb")
	await wait(0.9)
	runner._expect(pulled.global_position.x < from - 5.0 and hurt(near) > 0, "an arcane orb drags them in (%.0f px)" % (from - pulled.global_position.x))
	become(&"bard", &"warcaller")
	await clear()
	await cast(&"encore")
	await wait(0.6)
	pc.global_position = center + Vector2(90.0, 0.0)
	var late := await dummy(120.0)
	await wait(0.8)
	runner._expect(hurt(late) > 0, "an encore plays from wherever you have got to")
	become(&"bard", &"dissident")
	await clear()
	var lost := await dummy(40.0)
	lost.target = pc
	await cast(&"blackout", 1, 40.0)
	await wait(0.7)
	runner._expect(lost.target == null, "in a blackout they lose track of you")
	become(&"bard", &"")
	await clear()
	var edge := await dummy(90.0)
	from = edge.global_position.x
	await cast(&"mosh_pit", 1, 60.0)
	await wait(2.0)
	runner._expect(edge.global_position.x < from - 8.0, "a mosh pit drags them to the middle")
	become(&"pyromancer", &"necromancer")
	await clear()
	var dead := await dummy(40.0)
	var by := await dummy(66.0)
	Corpse.spawn(dead, &"physical")
	dead.queue_free()
	await wait(0.1)
	await cast(&"cost_of_death")
	await wait(1.0)
	runner._expect(get_tree().get_nodes_in_group("corpses").is_empty() and hurt(by) > int(28 * 1.3), "bodies in the ring burst (%d)" % hurt(by))
	await clear()
	dead = await dummy(90.0)
	Corpse.spawn(dead, &"physical")
	dead.queue_free()
	await wait(0.1)
	await cast(&"raise_dead")
	var risen := get_tree().get_nodes_in_group("allies")
	runner._expect(risen.size() == 2 and get_tree().get_nodes_in_group("corpses").is_empty(), "ghouls climb out of the bodies")


## The after-images of a slide stay where they were shed, behind the contestant, and the body goes hands first.
func _palm_slide() -> void:
	await clear()
	hands.move = Vector2.LEFT
	await dodge()
	await wait(0.12)
	var wake: DashFx = null
	for node in pc.world.get_children():
		if node is DashFx:
			wake = node
	runner._expect(wake != null and wake.get_child_count() >= 2, "a palm slide leaves after-images")
	if wake:
		for ghost: Node2D in wake.get_children():
			runner._expect(not ghost.is_physics_interpolated(), "an after-image never slides in from somewhere else")
			runner._expect(ghost.global_position.x > pc.global_position.x - 1.0, "and is never ahead of the slide")
	runner._expect((pc.get("_sprite") as ActorSprite).flip_h, "a slide to the left faces left, wherever the aim is")
	hands.move = Vector2.ZERO
	await wait(0.4)


func _odds_and_ends() -> void:
	become(&"monk", &"")
	await clear()
	var foe := await dummy(18.0)
	var behind := await dummy(-18.0)
	# Awake, with a swing of its own to get to.
	foe.set("_stun_time", 0.0)
	var hits := [0]
	var count := func(target: Node, _r: DamageResult, _s: Node) -> void:
		if target == foe:
			hits[0] += 1
	EventBus.damage_dealt.connect(count)
	await cast(&"flurry")
	await wait(0.3)
	runner._expect(foe.is_stunned(), "a flurry holds whoever it is hitting")
	runner._expect(foe.global_position.distance_to(pc.global_position) < 24.0, "and keeps them in reach until the end")
	await wait(0.8)
	EventBus.damage_dealt.disconnect(count)
	runner._expect(hits[0] == 5, "a flurry is five blows (%d)" % hits[0])
	runner._expect(hurt(behind) == hurt(foe), "it lands behind you as well (%d, %d)" % [hurt(behind), hurt(foe)])
	runner._expect(foe.global_position.distance_to(pc.global_position) > 35.0 and behind.global_position.distance_to(pc.global_position) > 35.0,
		"the last kick throws them off you")
	await _palm_slide()
	become(&"bard", &"dissident")
	await clear()
	foe = await dummy(30.0)
	foe.target = pc
	await dodge()
	runner._expect(foe.target == null, "a stage exit leaves them looking at where you were")
	become(&"pyromancer", &"pyromancer_fire")
	await clear()
	foe = await dummy(4.0, 8.0)
	hands.move = Vector2.RIGHT
	await dodge()
	hands.move = Vector2.ZERO
	await wait(0.8)
	runner._expect(hurt(foe) > 0, "a flame blink leaves the floor burning")
	become(&"rogue", &"shadow")
	await clear()
	hands.move = Vector2.RIGHT
	await dodge()
	hands.move = Vector2.ZERO
	runner._expect(float(pc.get("_opening_left")) > 1.0, "out of the shadows, the next swing counts")
	await clear()
	await wait(0.2)
