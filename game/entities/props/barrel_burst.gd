class_name BarrelBurst
extends Node2D
## What comes out of a broken barrel (PropRules.BARRELS): a toxic drum leaves a pool, a brandy barrel goes up and
## leaves a fire. It bites everyone standing in it, so where you break one matters. Stays as long as its pool
## does, because it is the damage's source: the death notice names it (display_name).

var skin: StringName
var depth := 1
var world: Node2D
## Who broke it: gets the credit for what it does to the locals.
var by: PlayerCharacter
var _left := 0.0


func setup(p_skin: StringName, at: Vector2, p_depth: int, p_world: Node2D, p_by: PlayerCharacter) -> BarrelBurst:
	skin = p_skin
	position = at
	depth = p_depth
	world = p_world
	by = p_by
	return self


func display_name() -> String:
	return str(PropRules.BARRELS[skin].name)


func _ready() -> void:
	var def: Dictionary = PropRules.BARRELS[skin]
	_left = float(def.pool_time) + 1.0
	for faction: int in [Faction.PLAYER, Faction.ENEMY]:
		if float(def.blast) > 0.0:
			var blast := Explosion.new().setup(faction, global_position, float(def.blast), _spec("blast_damage", faction, &"blast"), def.color)
			# One blast to look at, two to be hit by.
			blast.own_fx = faction == Faction.ENEMY
			blast.visible = faction == Faction.PLAYER
			world.add_child(blast)
		var pool := SkillZone.new().setup(faction, global_position, PackedVector2Array(), float(def.pool), float(def.pool_time),
			SkillZone.DEFAULT_TICK, _spec("pool_damage", faction, def.type), def.color)
		pool.unseen = faction == Faction.ENEMY
		SkillZone.ground_layer(world).add_child(pool)


func _physics_process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		queue_free()


## `faction` is the side it hits for: ENEMY hurts contestants.
func _spec(key: String, faction: int, type: StringName) -> DamageSpec:
	var def: Dictionary = PropRules.BARRELS[skin]
	var spec := DamageSpec.new(PropRules.barrel_damage(skin, key, depth, faction == Faction.ENEMY), 160.0 if key == "blast_damage" else 0.0)
	spec.damage_type = type
	spec.source = self if faction == Faction.ENEMY or not is_instance_valid(by) else by
	if key == "blast_damage":
		spec.shake = 3.0
	elif float(def.slow) > 0.0:
		spec.status = {"slow": float(def.slow), "slow_time": 0.8}
	return spec
