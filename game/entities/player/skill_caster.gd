class_name SkillCaster
extends RefCounted
## Performs a contestant's ranged and utility skill deliveries from SkillDefinition data: projectile,
## lob, nova, buff, zone, trap, remote_view, remote_charge and summon (Ally). Melee combos, strikes and dashes are
## player states (PlayerCharacter) because they move the body. Damage follows BalanceSim's formula:
## base x rank factor x DAMAGE stat x attribute scaling.

const MUZZLE := 6.0


## A DamageSpec for a skill hit. base_damage is already rank-scaled (params_at's "damage", or a
## combo step's damage x damage_factor).
static func make_spec(player: PlayerCharacter, def: SkillDefinition, params: Dictionary, base_damage: float) -> DamageSpec:
	# A biome weapon brings its own trick to whatever attack it is used for.
	var p := WeaponTrick.folded(params, player.build.weapon_trick()) if def.basic else params
	var stats := player.stats
	var amount := base_damage * stats.get_value(StatBlock.DAMAGE) * Attributes.scaling(stats, def.scaling)
	var spec := DamageSpec.new(amount, float(p.get("knockback", 0.0)))
	spec.damage_type = def.damage_type_in(p)
	spec.crit_chance = stats.get_value(StatBlock.CRIT_CHANCE)
	spec.crit_multiplier = stats.get_value(StatBlock.CRIT_MULTIPLIER)
	spec.stagger = Stagger.force_of(player.build.stagger_force(), spec.damage_type, p)
	spec.hitstop = float(p.get("hitstop", 0.0))
	spec.shake = float(p.get("shake", 0.0))
	var melee := def.tags.has("melee")
	spec.ambush_multiplier = StealthRules.ambush(float(p.get("ambush", PlayerCharacter.AMBUSH_MULTIPLIER if melee else 1.0)), melee)
	if p.has("burn_dps"):
		spec.status = {"burn_dps": float(p.burn_dps) * Attributes.scaling(stats, def.scaling),
			"burn_time": float(p.get("burn_time", 2.0))}
	if p.has("bleed_dps"):
		var status := spec.status.duplicate()
		status["bleed_dps"] = float(p.bleed_dps) * stats.get_value(StatBlock.DAMAGE) * Attributes.scaling(stats, def.scaling)
		status["bleed_time"] = float(p.get("bleed_time", 3.0))
		spec.status = status
	# Crowd-control riders a hit can carry (Feedback's stun, Quake's root, Venom Vial's slow...). A buff's
	# "slow" is its own aura (Spotlight), and a trap applies its own root, so neither goes on the spec.
	if def.delivery != &"buff":
		var control := spec.status.duplicate()
		for key: String in ["stun_time", "root_time", "slow", "slow_time"]:
			if key == "root_time" and def.delivery == &"trap":
				continue
			if float(p.get(key, 0.0)) > 0.0:
				control[key] = float(p[key])
		if control.has("slow_time") and not control.has("slow"):
			control["slow"] = 0.3
		spec.status = control
	spec.riders = HitRiders.from_params(p)
	spec.source = player
	spec.skill = def.id
	return spec


## Where an aimed skill lands for a desired target: clamped to max_range and stopped short of walls.
static func aimed_point(player: PlayerCharacter, desired: Vector2, max_range: float) -> Vector2:
	var from := player.global_position
	var to := from + (desired - from).limit_length(max_range)
	return LobbedProjectile.impact_point(player.get_world_2d().direct_space_state, from, to)


## Casts a non-melee skill. `target` is the aimed point (aimed skills) or ignored. Returns false if
## the delivery isn't one this caster handles.
static func cast(player: PlayerCharacter, def: SkillDefinition, rank: int, target: Vector2) -> bool:
	var p := def.params_at(rank)
	var world := player.world
	match def.delivery:
		&"projectile":
			fire_projectiles(player, def, p, make_spec(player, def, p, float(p.damage)), player.facing)
		&"lob":
			var lob := LobbedProjectile.new().setup(Faction.PLAYER, player.global_position + Vector2(0, -1), target,
				float(p.flight), float(p.radius), make_spec(player, def, p, float(p.damage)), def.color)
			lob.noise = float(p.get("explosion_noise", 0.0))
			lob.cluster = int(p.get("cluster", 0))
			lob.lure = float(p.get("lure", 0.0))
			if float(p.get("zone_dps", 0.0)) > 0.0:
				# What's left of the bottle (Liquid Courage, Venom Vial).
				lob.puddle_time = float(p.zone_time)
				lob.puddle_tick = SkillZone.DEFAULT_TICK
				lob.puddle_spec = make_spec(player, def, {"damage_type": p.get("damage_type", "physical")},
					float(p.zone_dps) * SkillZone.DEFAULT_TICK)
			world.add_child(lob)
		&"nova":
			_cast_nova(player, def, p)
		&"buff":
			player.apply_buff(def, p)
			# A song or a shout reaches the rest of the party too (Rousing Chorus, Power Ballad).
			if float(p.get("party_radius", 0.0)) > 0.0:
				for other in PlayerRegistry.get_alive_players():
					var mate := other as PlayerCharacter
					if mate and mate != player and mate.global_position.distance_to(player.global_position) <= float(p.party_radius):
						# The beat of War Drums comes from the drummer, not from everyone in earshot.
						var heard := p.duplicate()
						heard.erase("beat")
						mate.apply_buff(def, heard)
			# Smoke Bomb: hunters nearby lose track of you for a few seconds.
			if float(p.get("vanish_radius", 0.0)) > 0.0:
				for node in player.get_tree().get_nodes_in_group("enemies"):
					var foe := node as EnemyBase
					if foe and foe.is_alive() and foe.global_position.distance_to(player.global_position) <= float(p.vanish_radius):
						foe.lose_track(float(p.get("blind_time", 3.0)))
			if p.has("slow_radius"):
				for node in player.get_tree().get_nodes_in_group("enemies"):
					var e := node as EnemyBase
					if e and e.is_alive() and e.global_position.distance_to(player.global_position) <= float(p.slow_radius):
						e.apply_status({"slow": float(p.slow), "slow_time": float(p.slow_time)}, player)
		&"zone":
			var spec := make_spec(player, def, p, float(p.damage))
			# Mosh Pit: every bite drags them back towards the middle.
			spec.knockback = -float(p.get("pull", 0.0))
			var zone := SkillZone.new().setup(Faction.PLAYER, target, zone_offsets(player, target, p),
				float(p.radius), float(p.duration), float(p.tick), spec, def.color)
			zone.look = StringName(str(p.get("look", "")))
			zone.blind_time = float(p.get("blind_time", 0.0))
			SkillZone.ground_layer(world).add_child(zone)
			if p.has("collapse"):
				# Singularity: whatever it gathered is there when it goes.
				var last := make_spec(player, def, p, float(p.damage) * float(p.collapse.share))
				last.knockback = float(p.collapse.knockback)
				SkillBeat.after(player, float(p.duration), func() -> void:
					world.add_child(Explosion.new().setup(Faction.PLAYER, target, float(p.collapse.radius), last, def.color)))
		&"barrage":
			_cast_barrage(player, def, p, target)
		&"fissure":
			_cast_fissure(player, def, p)
		&"trap":
			var spec := make_spec(player, def, p, float(p.damage))
			spec.status = {"root_time": float(p.root_time)}
			world.add_child(SkillTrap.new().setup(target, float(p.radius), float(p.lifetime), spec, def.color))
		&"remote_view":
			world.add_child(VisionBeacon.new().setup(target, float(p.vision_radius), float(p.duration), def.color))
		&"remote_charge":
			var charge := RemoteCharge.new().setup(target, float(p.radius), float(p.get("explosion_noise", 0.0)),
				make_spec(player, def, p, float(p.damage)), def.color)
			world.add_child(charge)
			player.remote_charges[def.id] = charge
		&"summon":
			var dmg := make_spec(player, def, p, float(p.damage)).amount
			if p.has("feast"):
				# Group Burial: one thing out of every body there is, and the more there are the worse it is.
				var bodies := 0
				while bodies < int(p.feast.max):
					var meal := _nearest_corpse(player, player.global_position, 150.0)
					if meal == null:
						break
					_spend_corpse(meal)
					bodies += 1
				dmg *= 1.0 + float(p.feast.share) * bodies
				p["bulk"] = float(p.get("bulk", 1.0)) + float(p.feast.bulk) * bodies
				p["bite_radius"] = float(p.bite_radius) + 1.5 * bodies
			for i in int(p.get("count", 1)):
				var at := player.global_position + Vector2(-12, 8).rotated(i * PI * 0.7)
				if bool(p.get("from_corpses", false)):
					# Raise Dead: out of the nearest body, if there is one to spare.
					var body := _nearest_corpse(player, player.global_position, 130.0)
					if body:
						at = body.global_position
						_spend_corpse(body)
				var ally := Ally.new().setup(player, at, p, dmg, def.color)
				world.add_child(ally)
				EventBus.ally_summoned.emit(player, ally)
		_:
			return false
	if def.noise > 0.0:
		EventBus.noise_emitted.emit(player.global_position, def.noise, player)
	return true


## A ring rolling out, or several on a beat (`pulses`: {at, scale, share}): Quake's aftershocks each reach further
## from where it was cast; a held note or an encore (`follow`) comes from wherever you are by then.
static func _cast_nova(player: PlayerCharacter, def: SkillDefinition, p: Dictionary) -> void:
	var spec := make_spec(player, def, p, float(p.damage))
	var from := player.global_position
	var pulses: Array = p.get("pulses", [{"at": 0.0, "scale": 1.0, "share": 1.0}])
	for i in pulses.size():
		var pulse: Dictionary = pulses[i]
		SkillBeat.after(player, float(pulse.at), func() -> void:
			var hit := spec.copy()
			hit.amount *= float(pulse.share)
			var nova := FlameNova.new().setup(Faction.PLAYER, player.global_position if bool(p.get("follow", false)) else from,
				float(p.radius) * float(pulse.scale), hit, def.color, float(p.get("explosion_noise", 0.0)) if i == 0 else 0.0)
			nova.look = nova_look(def, p)
			player.world.add_child(nova))
	if p.has("corpse_burst"):
		_burst_corpses(player, def, p)


## Cost of Death: the bodies caught in the ring go off too.
static func _burst_corpses(player: PlayerCharacter, def: SkillDefinition, p: Dictionary) -> void:
	var burst: Dictionary = p.corpse_burst
	for i in int(burst.max):
		var body := _nearest_corpse(player, player.global_position, float(p.radius))
		if body == null:
			return
		var at := body.global_position
		_spend_corpse(body)
		var spec := make_spec(player, def, p, float(p.damage) * float(burst.share))
		SkillBeat.after(player, 0.2 + 0.1 * i, func() -> void:
			var blast := FlameNova.new().setup(Faction.PLAYER, at, float(burst.radius), spec, def.color)
			blast.look = &"blood"
			player.world.add_child(blast))


static func _nearest_corpse(player: PlayerCharacter, from: Vector2, reach: float) -> Corpse:
	var best: Corpse = null
	for node in player.get_tree().get_nodes_in_group("corpses"):
		var body := node as Corpse
		if body == null or body.is_queued_for_deletion():
			continue
		var d := body.global_position.distance_to(from)
		if d <= reach and PlayerCharacter.clear_line(player, body.global_position):
			best = body
			reach = d
	return best


static func _spend_corpse(body: Corpse) -> void:
	body.remove_from_group("corpses")
	body.queue_free()


## Stone Spikes: they come up one after another, away from you, until the row ends or meets a wall.
static func _cast_fissure(player: PlayerCharacter, def: SkillDefinition, p: Dictionary) -> void:
	var from := player.global_position
	var dir := player.facing
	var length := aimed_point(player, from + dir * float(p.length), float(p.length)).distance_to(from)
	var spec := make_spec(player, def, p, float(p.damage))
	var hit_list := {}
	var step := float(p.radius) * 1.5
	for i in maxi(1, int(length / step)):
		var at := from + dir * step * (i + 1)
		SkillBeat.after(player, float(p.step_time) * i, func() -> void:
			var spike := FlameNova.new().setup(Faction.PLAYER, at, float(p.radius), spec, def.color)
			spike.look = &"earth"
			player.world.add_child(spike)
			spike.hitbox.share_hits(hit_list))


## Things falling out of the ceiling (`barrage`): `count` of them over `over` seconds, spread through `scatter` round
## the point, each taking `fall` to land. `seek` ones pick someone to land on. No dice: the pattern is a sunflower.
static func _cast_barrage(player: PlayerCharacter, def: SkillDefinition, p: Dictionary, target: Vector2) -> void:
	var count := int(p.count)
	var spec := make_spec(player, def, p, float(p.damage))
	var burn: DamageSpec = null
	if float(p.get("zone_dps", 0.0)) > 0.0:
		burn = make_spec(player, def, {"damage_type": p.get("damage_type", "physical")}, float(p.zone_dps) * SkillZone.DEFAULT_TICK)
	var given := {}
	for i in count:
		SkillBeat.after(player, float(p.over) * i / maxi(1, count), func() -> void:
			# Stepping through the seeds of the sunflower out of order, so it doesn't fall in a spiral.
			var k := (i * 7) % count if count % 7 != 0 else i
			var offset := Vector2.from_angle(k * 2.4) * float(p.scatter) * sqrt(float(k) / maxi(1, count)) * Vector2(1.0, 0.75)
			var at := LobbedProjectile.impact_point(player.get_world_2d().direct_space_state, target, target + offset)
			if bool(p.get("seek", false)):
				var prey := _least_hit(player, target, float(p.scatter), given)
				if prey:
					given[prey.get_instance_id()] = int(given.get(prey.get_instance_id(), 0)) + 1
					at = prey.global_position
			var strike := SkyStrike.new().setup(at, float(p.radius), float(p.fall), spec, StringName(str(p.sky)), def.color)
			strike.noise = float(p.get("explosion_noise", 0.0)) if i == 0 else 0.0
			strike.ring = p.get("ring", {})
			strike.zone_spec = burn
			strike.zone_time = float(p.get("zone_time", 0.0))
			player.world.add_child(strike))


## Whoever near `point` has had the least fall on them so far (nearest first), or null.
static func _least_hit(player: PlayerCharacter, point: Vector2, reach: float, given: Dictionary) -> EnemyBase:
	var best: EnemyBase = null
	var best_score := INF
	var space := player.get_world_2d().direct_space_state
	for node in player.get_tree().get_nodes_in_group("enemies"):
		var e := node as EnemyBase
		if e == null or not e.is_alive():
			continue
		var d := e.global_position.distance_to(point)
		if d > reach + e.body_radius or not space.intersect_ray(PhysicsRayQueryParameters2D.create(point, e.global_position, Layers.WORLD)).is_empty():
			continue
		var score := int(given.get(e.get_instance_id(), 0)) * 1000.0 + d
		if score < best_score:
			best = e
			best_score = score
	return best


## Spends a round of the contestant's loaded special ammo on a basic shot, if it fits this skill (its
## tag), and folds its effects into the shot params and spec. Returns the ammo used, or null.
static func apply_ammo(player: PlayerCharacter, def: SkillDefinition, shot: Dictionary, spec: DamageSpec) -> AmmoDefinition:
	var loaded := player.build.loaded_ammo()
	if loaded == null or not def.tags.has(String(loaded.tag)):
		return null
	var ammo := player.build.use_ammo()
	spec.amount *= ammo.damage_mult
	shot["pierce"] = int(shot.get("pierce", 0)) + ammo.pierce
	if not ammo.status.is_empty():
		var status := spec.status.duplicate()
		for key: Variant in ammo.status:
			status[str(key)] = float(ammo.status[key])
		spec.status = status
	if ammo.explode_radius > 0.0:
		shot["explode_radius"] = ammo.explode_radius
		shot["explosion_noise"] = ammo.explosion_noise
	shot["color"] = ammo.color
	shot["trail"] = ammo.trail
	if player.build.ammo_count(ammo.id) <= 0 and player.world:
		player.world.add_child(FloatingText.new().setup(player.global_position + Vector2(0, -28),
			"OUT OF %s" % ammo.display_name.to_upper(), Color(1.0, 0.6, 0.4), 8, 1.0))
	return ammo


## Fires `count` shots fanned over `spread` radians around a direction. A "color" param (special
## ammo) overrides the skill's colour.
## How a nova is drawn (FlameNova.LOOKS; playtest 2026-12-19: every class's nova was a ring of fire).
## params.look wins; otherwise the damage type and tags pick it.
static func nova_look(def: SkillDefinition, p: Dictionary) -> StringName:
	if p.has("look"):
		return StringName(str(p.look))
	var dt := def.damage_type_in(p)
	if Explosion.FIERY.has(dt):
		return &"fire"
	if def.tags.has("earth"):
		return &"earth"
	if def.tags.has("sound"):
		return &"sound"
	if def.tags.has("bleed"):
		return &"blood"
	if dt == &"arcane" or dt == &"magic":
		return &"arcane"
	if def.id == &"midas_touch":
		return &"gold"
	return &"impact"


static func fire_projectiles(player: PlayerCharacter, def: SkillDefinition, p: Dictionary, spec: DamageSpec,
		direction: Vector2) -> void:
	var count := maxi(1, int(p.get("count", 1)))
	var spread := float(p.get("spread", 0.0))
	var shot := (WeaponTrick.folded(p, player.build.weapon_trick()) if def.basic else p).duplicate()
	shot["style"] = str(p.get("style", "arrow" if def.tags.has("bow") else "bolt"))
	if p.has("series"):
		# Crescendo: one after another down the line you're facing by then, each bigger than the last.
		for i in count:
			SkillBeat.after(player, float(p.series) * i, func() -> void:
				var note := shot.duplicate()
				var bigger := float(p.get("series_grow", 1.0)) * i
				note["radius"] = float(p.radius) * (1.0 + 0.45 * bigger)
				var hit := spec.copy()
				hit.amount *= 1.0 + 0.2 * bigger
				player.world.add_child(SkillProjectile.new().setup(Faction.PLAYER, player.global_position + player.facing * MUZZLE,
					player.facing, hit, note, def.color)))
		return
	if p.has("abreast"):
		# A rank of them, side by side, the middle a step ahead (Stampede, Wall of Sound).
		for i in count:
			var lane := i - (count - 1) * 0.5
			var from := player.global_position + direction * (MUZZLE - absf(lane) * float(p.get("stagger_back", 0.0))) \
				+ direction.orthogonal() * lane * float(p.abreast)
			if PlayerCharacter.clear_line(player, from):
				player.world.add_child(SkillProjectile.new().setup(Faction.PLAYER, from, direction, spec, shot, def.color))
		return
	for i in count:
		var angle := 0.0 if count == 1 else lerpf(-spread * 0.5, spread * 0.5, float(i) / (count - 1))
		var dir := direction.rotated(angle)
		player.world.add_child(SkillProjectile.new().setup(Faction.PLAYER, player.global_position + dir * MUZZLE,
			dir, spec, shot, shot.get("color", def.color)))


## Circle centers for a zone, relative to its target: a line across the aim if it has a "length".
static func zone_offsets(player: PlayerCharacter, target: Vector2, p: Dictionary) -> PackedVector2Array:
	var length := float(p.get("length", 0.0))
	var radius := float(p.radius)
	if length <= radius * 2.0:
		return PackedVector2Array([Vector2.ZERO])
	var aim := target - player.global_position
	var across := (aim.orthogonal() if aim.length() > 1.0 else player.facing.orthogonal()).normalized()
	var count := int(ceil(length / (radius * 1.4))) + 1
	var out := PackedVector2Array()
	for i in count:
		out.append(across * lerpf(-length * 0.5, length * 0.5, float(i) / (count - 1)))
	return out
