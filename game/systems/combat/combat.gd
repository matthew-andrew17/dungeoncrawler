class_name Combat
## The single place where hits are resolved (future host-authoritative boundary for online co-op).

## How near a pull brings somebody.
const PULL_STOPS := 20.0


static func apply_hit(hitbox: Hitbox, hurtbox: Hurtbox) -> DamageResult:
	var health := hurtbox.health
	if health == null or not health.is_alive() or health.is_invulnerable():
		return null
	var spec := hitbox.spec
	var target := hurtbox.get_parent()
	var wearer := target as PlayerCharacter
	var attacker := spec.source as PlayerCharacter if is_instance_valid(spec.source) else null
	if wearer != null and ItemPowers.ignores_hit(wearer.build.powers(), wearer.first_hit_spent):
		wearer.first_hit_spent = true  # kneepads: the first hit of the floor does nothing
		return null
	var armor := hurtbox.stats.get_value(StatBlock.ARMOR) if hurtbox.stats else 0.0
	# A Riposte turns the blow aside, and answers it.
	if wearer != null and wearer.try_parry(spec):
		return null
	var ambush: bool = target.has_method("is_aware") and not target.is_aware()
	if attacker != null or wearer != null:
		spec = _with_powers(spec, attacker, wearer, ambush, creature_type_of(target), target)
	var result := Damage.resolve(spec, armor, Rng.stream(&"combat").randf(), ambush, creature_type_of(target),
		resistance_of(hurtbox.stats, spec.damage_type))
	# EnemyBase.is_aware() is false for AMBUSH_GRACE after the "!", so the waking blow and the
	# follow-ups inside the window all read as ambushes.
	result.unaware = ambush
	var direction := hurtbox.global_position - hitbox.knockback_origin()
	if direction.length_squared() < 0.01:
		direction = Vector2.RIGHT
	result.knockback = direction.normalized() * spec.knockback
	result.stagger = spec.stagger
	result.position = hurtbox.global_position
	if not health.apply_damage(result):
		return null

	# The stagger went by the full shove; how far it carries depends on who is being shoved.
	var foe := target as EnemyBase
	if foe:
		result.knockback *= Stagger.shove_taken(foe.definition)
	if spec.knockback < 0.0:
		# A pull ends at the puller's feet, not out the other side.
		var gap := maxf(0.0, (hurtbox.global_position - hitbox.knockback_origin()).length() - PULL_STOPS)
		result.knockback = result.knockback.limit_length(sqrt(2.0 * Actor.KNOCKBACK_FRICTION * gap))
	if target.has_method("apply_knockback"):
		target.apply_knockback(result.knockback)
	var source: Node = spec.source if is_instance_valid(spec.source) else null
	EventBus.damage_dealt.emit(target, result, source)
	if result.killed:
		if attacker != null and target is EnemyBase:
			attacker.on_kill()
		EventBus.entity_died.emit(target, source)
	elif not spec.status.is_empty() and target.has_method("apply_status"):
		target.apply_status(spec.status, source)
	if attacker != null and not spec.riders.is_empty() and target is Node2D:
		HitEffects.landed(attacker, target as Node2D, spec, result.knockback)
	if wearer != null:
		wearer.on_struck(spec)
	GameFeel.hitstop(spec.hitstop * (1.5 if result.is_crit else 1.0))
	GameFeel.shake(spec.shake)
	return result


## A copy of the spec with Celebrity unique powers applied (screech, ladle, tenure, scrutiny, grave dust),
## or the spec itself when nobody involved wears one.
static func _with_powers(spec: DamageSpec, attacker: PlayerCharacter, wearer: PlayerCharacter, ambush: bool,
		target_type: StringName, foe: Node = null) -> DamageSpec:
	var mult := 1.0
	var status := {}
	if attacker != null and not spec.riders.is_empty() and foe is EnemyBase:
		mult *= HitRiders.multiplier(spec.riders, HitEffects.situation(attacker, foe))
	if attacker != null:
		var powers := attacker.build.powers()
		if not powers.is_empty():
			var run := RunState.current
			mult *= ItemPowers.hit_multiplier(powers, run.depth if run else 1, ambush, target_type)
			attacker.power_hits += 1
			status = ItemPowers.hit_status(powers, attacker.power_hits)
	if wearer != null:
		mult *= wearer.guard_multiplier()
		mult *= ItemPowers.taken_multiplier(wearer.build.powers(), creature_type_of(spec.source if is_instance_valid(spec.source) else null))
	if is_equal_approx(mult, 1.0) and status.is_empty():
		return spec
	var out := spec.copy()
	out.amount *= mult
	out.status.merge(status)
	return out


## The creature type a hit target counts as (Damage.TYPE_CHART); empty for players and props.
static func creature_type_of(target: Node) -> StringName:
	var enemy := target as EnemyBase
	return enemy.definition.creature_type if enemy and enemy.definition else &""


## The target's resistance to a damage type (0 without stats or a resist stat for it).
static func resistance_of(stats: StatBlock, damage_type: StringName) -> float:
	var stat := Damage.resist_stat(damage_type)
	return stats.get_value(stat) if stats and stat != &"" else 0.0


## A follow-up blow with no hitbox of its own (HitEffects: a slam into a wall, burst pressure points): the same
## armour, crit and type rules as any other hit, without the shove or the riders.
static func apply_direct(target: Actor, spec: DamageSpec) -> DamageResult:
	if target.health == null or not target.health.is_alive() or target.health.is_invulnerable():
		return null
	var result := Damage.resolve(spec, target.stats.get_value(StatBlock.ARMOR), Rng.stream(&"combat").randf(), false,
		creature_type_of(target), resistance_of(target.stats, spec.damage_type))
	result.position = target.global_position
	if not target.health.apply_damage(result):
		return null
	var source: Node = spec.source if is_instance_valid(spec.source) else null
	EventBus.damage_dealt.emit(target, result, source)
	if result.killed:
		var attacker := source as PlayerCharacter
		if attacker != null and target is EnemyBase:
			attacker.on_kill()
		EventBus.entity_died.emit(target, source)
	return result


## Damage over time (burning): ignores armor, crits, grace and knockback. Returns null if ignored.
static func apply_dot(target: Actor, amount: float, damage_type: StringName, source: Node) -> DamageResult:
	var health := target.health
	if health == null or not health.is_alive() or health.invulnerable or health.shielded or amount <= 0.0:
		return null
	var result := DamageResult.new()
	result.damage_type = damage_type
	# Burning undead burn faster, but DoT ticks don't count as super-effective hits (no bark or hype spam).
	var raw := amount * Damage.effectiveness(damage_type, creature_type_of(target))
	result.amount = maxi(1, roundi(Damage.resist(raw, resistance_of(target.stats, damage_type))))
	result.position = target.global_position + Vector2(0, -10)
	# DoT ticks neither wait for nor restart the target's post-hit grace.
	var grace := health.grace_period
	var left := health._grace_left
	health.grace_period = 0.0
	health._grace_left = 0.0
	var landed := health.apply_damage(result)
	health.grace_period = grace
	health._grace_left = left
	if not landed:
		return null
	var credited: Node = source if is_instance_valid(source) else null
	EventBus.damage_dealt.emit(target, result, credited)
	if result.killed:
		EventBus.entity_died.emit(target, credited)
	return result
