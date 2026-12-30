class_name HitEffects
extends RefCounted
## The live half of HitRiders: reads the situation for the damage riders, and does what a landed hit does next
## (pockets the gold, slams them into the wall, bursts the pressure points). Called by Combat.apply_hit for
## contestants' hits only.

const PRESSURE_TIME := 6.0
const PRESSURE_ROOT := 0.8
const KINDLE_RADIUS := 22.0
const CAROM_WIDTH := 13.0
const SLAM_STUN := 0.5
const MARK_DAMAGE := 1.35


static func situation(attacker: PlayerCharacter, target: Node2D) -> Dictionary:
	var to := target.global_position - attacker.global_position
	var at := {"distance": to.length(), "hurt": 1.0 - float(attacker.health.current) / maxf(1.0, attacker.health.max_health)}
	var actor := target as Actor
	if actor:
		at["held"] = actor.is_slowed() or actor.is_rooted() or actor.is_stunned()
		at["target_health"] = float(actor.health.current) / maxf(1.0, actor.health.max_health)
		at["behind"] = HitRiders.is_behind(to, actor.facing)
	at["type"] = Combat.creature_type_of(target)
	var crowd := 0
	for node in attacker.get_tree().get_nodes_in_group("enemies"):
		var e := node as EnemyBase
		if e and e.is_alive() and e.global_position.distance_to(attacker.global_position) <= HitRiders.CROWD_RADIUS:
			crowd += 1
	at["crowd"] = crowd
	return at


static func landed(attacker: PlayerCharacter, target: Node2D, spec: DamageSpec, knockback: Vector2) -> void:
	var r := spec.riders
	var foe := target as EnemyBase
	if foe == null or attacker.world == null:
		return
	if r.has("mana_per_hit"):
		attacker.mana.restore(float(r.mana_per_hit))
	if r.has("heal_per_hit"):
		attacker.health.heal(maxi(1, roundi(attacker.health.max_health * float(r.heal_per_hit))))
	if r.has("steal") and foe.times_picked < HitRiders.PICKS_MAX:
		foe.times_picked += 1
		attacker.collect_pickup(Pickup.GOLD, int(r.steal))
		say(attacker, foe, "+$%d" % int(r.steal), Color(1.0, 0.85, 0.3))
	if r.has("kindle") and foe.is_burning():
		var burst := spec.share(float(r.kindle))
		burst.status = {}
		attacker.world.add_child(Explosion.new().setup(Faction.PLAYER, foe.global_position, KINDLE_RADIUS, burst, Color(1.0, 0.5, 0.15)))
	if not foe.is_alive():
		if r.has("kill_reset") and spec.skill != &"" and attacker.cooldown_left(spec.skill) > 0.0:
			attacker.cooldowns.erase(spec.skill)
			say(attacker, attacker, "AGAIN", Color(1.0, 0.85, 0.4))
		return
	if r.has("rupture") and foe.is_bleeding():
		var owed := foe.drain_bleed() * float(r.rupture)
		attacker.world.add_child(Puff.new().setup(foe.global_position + Vector2(0, -8), Color(0.55, 0.9, 0.2)))
		say(attacker, foe, "BURST", Color(0.7, 1.0, 0.35))
		Combat.apply_dot(foe, owed, &"physical", attacker)
		if not foe.is_alive():
			return
	if r.has("pin") and foe.definition.behavior != &"boss":
		foe.apply_status({"stun_time": float(r.pin)}, attacker)
	if r.has("fourth_root") or r.has("fourth_stun"):
		attacker.trick_hits += 1
		if attacker.trick_hits % HitRiders.NTH == 0 and foe.definition.behavior != &"boss":
			foe.apply_status({"root_time": float(r.get("fourth_root", 0.0)), "stun_time": float(r.get("fourth_stun", 0.0))}, attacker)
			attacker.world.add_child(Puff.new().setup(foe.global_position + Vector2(0, -8), Color(1.0, 0.92, 0.7)))
	if r.has("mark"):
		foe.mark(float(r.mark))
	if r.has("pressure") or r.has("pop"):
		_press(attacker, foe, spec)
	if (r.has("wall_slam") or r.has("carom")) and foe.definition.behavior != &"boss":
		_shoved(attacker, foe, spec, knockback)


## Pressure points: they add up on one enemy, and the full set (or a Pressure Wave) sets them all off.
static func _press(attacker: PlayerCharacter, foe: EnemyBase, spec: DamageSpec) -> void:
	var points := foe.press(int(spec.riders.get("pressure", 0.0)), PRESSURE_TIME)
	var share := 0.0
	if points >= HitRiders.PRESSURE_FULL:
		share = HitRiders.PRESSURE_BURST
	elif spec.riders.has("pop"):
		share = float(spec.riders.pop) * points
	if share <= 0.0:
		return
	foe.press(-points, 0.0)
	foe.apply_status({"root_time": PRESSURE_ROOT}, attacker)
	hurt(attacker, foe, spec, share)
	say(attacker, foe, "NERVE", Color(0.75, 0.95, 1.0))
	attacker.world.add_child(Puff.new().setup(foe.global_position + Vector2(0, -8), Color(0.75, 0.95, 1.0)))


## Follows the shove to where it ends. A wall in the way hurts and dazes; a carom hurts whoever is in the way.
static func _shoved(attacker: PlayerCharacter, foe: EnemyBase, spec: DamageSpec, knockback: Vector2) -> void:
	var far := HitRiders.shove_distance(knockback.length(), Actor.KNOCKBACK_FRICTION)
	if far < 4.0:
		return
	var from := foe.global_position
	var to := from + knockback.normalized() * (far + foe.body_radius)
	var wall := foe.get_world_2d().direct_space_state.intersect_ray(PhysicsRayQueryParameters2D.create(from, to, Layers.WORLD))
	if not wall.is_empty():
		to = wall.position
	# It takes the body a moment to get there; by then it may be gone (a lambda can't hold a freed node).
	var body: WeakRef = weakref(foe)
	SkillBeat.after(attacker, clampf(from.distance_to(to) / maxf(60.0, knockback.length()), 0.03, 0.3), func() -> void:
		var shoved := body.get_ref() as EnemyBase
		if not wall.is_empty() and spec.riders.has("wall_slam") and shoved != null and shoved.is_alive():
			shoved.apply_status({"stun_time": SLAM_STUN}, attacker)
			hurt(attacker, shoved, spec, float(spec.riders.wall_slam))
			say(attacker, shoved, "SLAM", Color(1.0, 0.9, 0.7))
			attacker.world.add_child(Puff.new().setup(to + Vector2(0, -6), Color(0.85, 0.8, 0.7)))
			GameFeel.shake(2.5)
		if spec.riders.has("carom"):
			for node in attacker.get_tree().get_nodes_in_group("enemies"):
				var other := node as EnemyBase
				if other == null or not other.is_alive() or other == shoved:
					continue
				var near := Geometry2D.get_closest_point_to_segment(other.global_position, from, to)
				if near.distance_to(other.global_position) <= CAROM_WIDTH + other.body_radius:
					hurt(attacker, other, spec, float(spec.riders.carom))
					if other.is_alive():
						other.apply_knockback((to - from).normalized() * 160.0))


## A follow-up blow with no hitbox of its own: the same rules as any other hit, no riders.
static func hurt(attacker: PlayerCharacter, foe: EnemyBase, spec: DamageSpec, share: float) -> void:
	var follow := spec.share(share)
	follow.status = {}
	Combat.apply_direct(foe, follow)


static func say(attacker: PlayerCharacter, foe: Node2D, text: String, color: Color) -> void:
	attacker.world.add_child(FloatingText.new().setup(foe.global_position + Vector2(0, -26), text, color, 7, 0.6))
