class_name Breakable
extends Node2D
## Smashable prop: a crate (sometimes coins, rarely an item), a vault loot chest (a pile of coins,
## a health orb, often a health potion, and one or two items) or office furniture (desks, plants, water coolers, copiers:
## obstacles first, loot almost never).
## or set dressing (`dressing`: what makes a room a kitchen; shots hit it and carry on).
## How much it takes is PropRules: a vase goes in one blow, a tomb doesn't. A barrel (PropRules.BARRELS) does
## something about it: BarrelBurst, after a fuse if it has one.
## Blocks movement and pathfinding while intact, but is not cover, so attacks can reach it.
## Only players can damage it (its hurtbox is on the enemy side).

const CRATE := &"crate"
const CHEST := &"chest"
## Everything that is furniture rather than a container.
const FURNITURE: Array[StringName] = [&"desk", &"plant", &"cooler", &"copier", &"dressing"]
const DRESSING := &"dressing"
## What EventBus.prop_broken calls one that went off.
const BARREL := &"barrel"
const FURNITURE_COIN_CHANCE := 0.2
const CRATE_ITEM_CHANCE := 0.04
const BREAK_NOISE := 120.0
## A barrel going off is heard further away.
const BLAST_NOISE := 220.0
## A knock rocks a piece for this long, this many pixels.
const ROCK_TIME := 0.18
const ROCK := 1.6

var kind: StringName = CRATE
## A prop sprite (SpriteMeta.PROPS) drawn instead of the code-drawn look (BiomeDefinition.prop_skins).
var skin: StringName = &""
## Drawn mirrored, so a piece against a left-hand wall faces into the room.
var flip := false
var cell: Vector2i
var map: ArenaMap
var world: Node2D
var health: HealthComponent
var _flash := 0.0
var _rock := 0.0
## Seconds left on a barrel's fuse; -1 while it isn't lit.
var _fuse := -1.0
var _depth := 1
## Chests twinkle now and then (a glint on the lock) so they read across a dim room.
const GLINT_PERIOD := 2.2
const GLINT_TIME := 0.35
var _glint := 0.0


func setup(p_kind: StringName, p_cell: Vector2i, p_map: ArenaMap, p_world: Node2D, p_skin: StringName = &"") -> Breakable:
	kind = p_kind
	skin = p_skin if SpriteMeta.PROPS.has(p_skin) else &""
	cell = p_cell
	map = p_map
	world = p_world
	position = map.cell_to_world(cell)
	name = "%s_%d_%d" % [kind, cell.x, cell.y]
	return self


func _ready() -> void:
	add_to_group("breakables")
	health = HealthComponent.new()
	add_child(health)
	_depth = RunState.current.depth if RunState.current else 1
	health.set_max(roundi(PropRules.health(kind, skin, _depth)), true)
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_broken)

	PropBody.add_to(self, 5.0 if kind == DRESSING else 7.0)

	var hurtbox := Hurtbox.new()
	add_child(hurtbox)
	hurtbox.setup(Faction.ENEMY, health, null, 9.0, Vector2(0, -5))
	map.set_cell_blocked(cell, true)
	# Only a chest's glint and a hit's flash need frames; a dressed map has a couple of hundred pieces.
	set_process(kind == CHEST)
	set_physics_process(false)


## A knock that doesn't break it still shows: it rocks, and chips fly.
func _on_damaged(result: DamageResult) -> void:
	_flash = 0.1
	_rock = ROCK_TIME
	if result.killed and PropRules.is_barrel(skin) and result.damage_type in Explosion.FIERY:
		_fuse = PropRules.FIRE_FUSE
	if health.is_alive() and FURNITURE.has(kind):
		world.add_child.call_deferred(Puff.new().setup(global_position + Vector2(0, -6), _dust()))
	set_process(true)
	queue_redraw()


func _dust() -> Color:
	if kind == &"copier" or PropRules.HARD_SKINS.has(skin):
		return Color("9a9a9a")
	return Color("8a6a4a")


func _process(delta: float) -> void:
	if kind == CHEST:
		var was := _glint < GLINT_TIME
		_glint = fmod(_glint + delta, GLINT_PERIOD)
		if was or _glint < GLINT_TIME:
			queue_redraw()
	if _flash > 0.0 or _rock > 0.0:
		_flash -= delta
		_rock -= delta
		queue_redraw()
	elif kind != CHEST:
		set_process(false)


func _on_broken() -> void:
	if PropRules.is_barrel(skin):
		_light_fuse()
		return
	map.set_cell_blocked(cell, false)
	var rng := Rng.stream(&"loot")
	if FURNITURE.has(kind):
		_break_furniture(rng)
		return
	var coins := rng.randi_range(10, 16) if kind == CHEST else (rng.randi_range(1, 3) if rng.randf() < 0.5 else 0)
	Pickup.spawn_gold(world, LootDropper.scaled_gold(coins), global_position, rng)
	if kind == CHEST:
		LootDropper.drop_items(world, global_position, rng, rng.randi_range(1, 2))
		LootDropper.maybe_drop_ammo(world, global_position, LootDropper.CHEST_AMMO_CHANCE)
		for potion in PotionDrops.in_chest(LootDropper.depth, Rng.stream(&"potions")):
			LootDropper.drop_potion(world, global_position, potion)
	elif rng.randf() < CRATE_ITEM_CHANCE:
		LootDropper.drop_items(world, global_position, rng, 1)
	if kind == CHEST or rng.randf() < 0.1:
		world.add_child.call_deferred(Pickup.new().setup(Pickup.HEALTH, LootDropper.HEALTH_ORB_AMOUNT, global_position, rng))
	world.add_child.call_deferred(Puff.new().setup(global_position, Color("8a6a4a")))
	EventBus.prop_broken.emit(kind, global_position)
	var player := PlayerRegistry.get_nearest(global_position)
	if player:
		EventBus.noise_emitted.emit(global_position, BREAK_NOISE, player)
	queue_free()


# --- Barrels ---

func _light_fuse() -> void:
	var fuse := float(PropRules.BARRELS[skin].fuse)
	if fuse <= 0.0:
		_burst()
		return
	# Lit by a flame, it's already on its way (_on_damaged).
	_fuse = fuse if _fuse < 0.0 else _fuse
	add_to_group("hazards")
	set_physics_process(true)


func _physics_process(delta: float) -> void:
	_fuse -= delta
	queue_redraw()
	if _fuse <= 0.0:
		set_physics_process(false)
		_burst()


func _burst() -> void:
	map.set_cell_blocked(cell, false)
	var by := PlayerRegistry.get_nearest(global_position) as PlayerCharacter
	world.add_child.call_deferred(BarrelBurst.new().setup(skin, global_position, _depth, world, by))
	EventBus.prop_broken.emit(BARREL, global_position)
	if by:
		EventBus.noise_emitted.emit(global_position, BLAST_NOISE if float(PropRules.BARRELS[skin].blast) > 0.0 else BREAK_NOISE, by)
	queue_free()


## The bots' hazard interface (BotBrain._find_danger): only while a fuse burns.
func is_telegraphing() -> bool:
	return _fuse > 0.0


func telegraph_progress() -> float:
	return 1.0 - _fuse / float(PropRules.BARRELS[skin].fuse)


func danger_zone() -> Dictionary:
	return {"position": global_position, "radius": float(PropRules.BARRELS[skin].blast)}


## The reach of the blast on the floor, filling as the fuse burns, and the spark on the lid.
func _draw_fuse() -> void:
	var def: Dictionary = PropRules.BARRELS[skin]
	var k := clampf(telegraph_progress(), 0.0, 1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, SkillZone.SQUASH))
	FastDraw.disc(self, Vector2.ZERO, float(def.blast) * k, Color(1.0, 0.3, 0.12, 0.22))
	FastDraw.ring(self, Vector2.ZERO, float(def.blast), Color(1.0, 0.4, 0.2, 0.8), 1.0)
	draw_set_transform(Vector2.ZERO)


func _break_furniture(rng: RandomNumberGenerator) -> void:
	if rng.randf() < FURNITURE_COIN_CHANCE:
		Pickup.spawn_gold(world, LootDropper.scaled_gold(rng.randi_range(1, 2)), global_position, rng)
	world.add_child.call_deferred(Puff.new().setup(global_position, _dust()))
	EventBus.prop_broken.emit(kind, global_position)
	var player := PlayerRegistry.get_nearest(global_position)
	if player:
		EventBus.noise_emitted.emit(global_position, BREAK_NOISE, player)
	queue_free()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	FastDraw.disc(self, Vector2.ZERO, 9.0, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO)
	var white := _flash > 0.0
	var at := Vector2(roundf(sin(_rock * 70.0) * ROCK * clampf(_rock / ROCK_TIME, 0.0, 1.0)), 0.0)
	var worn := Color.WHITE
	if _fuse > 0.0:
		_draw_fuse()
		worn = Color(1.7, 0.9, 0.7) if fmod(_fuse, 0.2) > 0.1 else Color.WHITE
		at.x = roundf(sin(_fuse * 60.0))
	elif FURNITURE.has(kind) and health.current < health.max_health * 0.5:
		# On its last legs.
		worn = Color(0.72, 0.68, 0.66)
	if skin != &"":
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(-1.0 if flip else 1.0, 1.0))
		PropSprite.draw(self, skin, at, Color(4, 4, 4) if white else worn)
		if _fuse > 0.0:
			var lid := at + Vector2(3, -19)
			FastDraw.disc(self, lid, 1.5 + absf(sin(_fuse * 40.0)) * 1.5, Color(1.0, 0.85, 0.4))
		draw_set_transform(Vector2.ZERO)
	elif FURNITURE.has(kind):
		_draw_furniture(white)
	elif kind == CHEST:
		_draw_box(Vector2(9, 4.5), 9.0, Color("c9a227"), Color("8a6d12"), Color("6b540c"), white)
		draw_rect(Rect2(-1.5, -9, 3, 4), Color.WHITE if white else Color("f4e4a1"))
		if _glint < GLINT_TIME:
			var k := sin(_glint / GLINT_TIME * PI)
			var c := Vector2(3.0, -13.0)
			var glow := Color(1.0, 0.97, 0.75, k)
			draw_line(c - Vector2(0, 5.0 * k), c + Vector2(0, 5.0 * k), glow, 1.0)
			draw_line(c - Vector2(4.0 * k, 0), c + Vector2(4.0 * k, 0), glow, 1.0)
			FastDraw.disc(self, c, 1.2 * k, glow)
	else:
		_draw_box(Vector2(7, 3.5), 9.0, Color("a07850"), Color("74543a"), Color("5c4230"), white)
		draw_line(Vector2(-7, -9), Vector2(0, -2), Color("4a3424"), 1.0)


## Small isometric box: top diamond plus two side faces.
func _draw_box(half: Vector2, h: float, top: Color, left: Color, right: Color, white: bool) -> void:
	if white:
		top = Color.WHITE
		left = Color.WHITE
		right = Color.WHITE
	var n := Vector2(0, -half.y - h)
	var e := Vector2(half.x, -h)
	var s := Vector2(0, half.y - h)
	var w := Vector2(-half.x, -h)
	draw_colored_polygon(PackedVector2Array([w, s, s + Vector2(0, h), w + Vector2(0, h)]), left)
	draw_colored_polygon(PackedVector2Array([s, e, e + Vector2(0, h), s + Vector2(0, h)]), right)
	draw_colored_polygon(PackedVector2Array([n, e, s, w]), top)


func _draw_furniture(white: bool) -> void:
	var w := func(c: Color) -> Color: return Color.WHITE if white else c
	match kind:
		&"desk":
			_draw_box(Vector2(10, 5), 6.0, Color("b8a68a"), Color("7a6a54"), Color("5e5040"), white)
			draw_rect(Rect2(-3, -16, 7, 5), w.call(Color("2a2e38")))
			draw_rect(Rect2(-2, -15, 5, 3), w.call(Color("6fb3d8")))
			draw_line(Vector2(0.5, -11), Vector2(0.5, -9), w.call(Color("2a2e38")), 1.0)
		&"plant":
			_draw_box(Vector2(4, 2), 5.0, Color("9a5a3a"), Color("74402a"), Color("5c3220"), white)
			for leaf: Vector2 in [Vector2(-3, -10), Vector2(3, -10), Vector2(0, -13), Vector2(-1, -8), Vector2(2, -7)]:
				FastDraw.disc(self, leaf, 3.0, w.call(Color("3f8a3a")))
		&"cooler":
			_draw_box(Vector2(4, 2), 9.0, Color("e8e8e8"), Color("b8b8b8"), Color("9a9a9a"), white)
			FastDraw.disc(self, Vector2(0, -14), 4.0, w.call(Color(0.55, 0.78, 0.95, 0.9)))
			draw_rect(Rect2(-1, -7, 2, 1), w.call(Color("3a6aa0")))
		&"copier":
			_draw_box(Vector2(8, 4), 11.0, Color("d0d0c8"), Color("9a9a92"), Color("7a7a72"), white)
			draw_rect(Rect2(-5, -14, 6, 2), w.call(Color("5fd068")))
