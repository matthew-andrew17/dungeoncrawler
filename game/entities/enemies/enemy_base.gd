class_name EnemyBase
extends Actor
## Shared enemy AI: Idle → Chase → Telegraph → Attack → Recover (Dead from anywhere).
## Targets come from PlayerRegistry (nearest alive player), never from a global player reference.

enum AI { IDLE, CHASE, TELEGRAPH, ATTACK, RECOVER, DEAD, FLEE }

## Hits that land within this many seconds of an enemy noticing you count as ambushes (see
## EnemyBase._aware_for): a melee sneak-in still gets its free swings, even though the blow
## itself woke them.
const AMBUSH_GRACE := 0.7

const DEATH_TIME := 0.35
const REPATH_INTERVAL := 0.4
## Perception v1: idle enemies notice players within aggro_radius only with a clear line of sight
## (walls block, pits don't). Noise wakes them through a wall only when very close.
const NOISE_THROUGH_WALLS := 48.0
const EYE_HEIGHT := Vector2(0, -8)
## The statue game (freeze_in_light): a contestant this close, facing within this cone (dot), holds it still.
const WATCH_RANGE := 220.0
const WATCH_DOT := 0.5
## Idle enemies amble around their spawn point instead of standing still.
const WANDER_RADIUS := 44.0
const WANDER_SPEED_FACTOR := 0.35
const WANDER_PAUSE := Vector2(1.0, 3.5)
const WANDER_GIVE_UP := 4.0
## A target that slips into a Green Room isn't forgotten: the enemy goes to where it last saw them
## (usually the door), keeps watching while it can still see them, and gives up this long after
## losing sight. It notices people more easily while it's searching.
const SEARCH_TIME := 6.0
const SEARCH_NOTICE_FACTOR := 1.5
const SEARCH_SPEED_FACTOR := 0.8
const SIGHT_MASK := Layers.WORLD | Layers.SIGHT
## Tall grass hides you from enemies farther away than this (pixels); closer, they see through it.
const COVER_SEE_RANGE := 64.0
## A death is never quite silent: unaware enemies this close that can see the spot (or are right
## next to it) go and look, even after a silent kill. They don't wake; they search.
const INVESTIGATE_RADIUS := 160.0
## Pack leaders (org elite_chance): tougher, hit harder, and buff pack mates near them.
const LEADER_HEALTH := 0.8
const LEADER_DAMAGE := 1.3
const AURA_RADIUS := 110.0
const AURA_DAMAGE := 1.2
const AURA_SPEED := 0.15
const AURA_INTERVAL := 0.4
## Morale: a pack of at least MORALE_MIN_PACK breaks when it has lost MORALE_LOSS of its members, or
## LEADERLESS_LOSS once its leader is among the dead; the survivors (never leaders, bosses or
## summons) run for FEAR_TIME, once. Playtest 2026-12-07: they panicked too easily (a leader's death
## alone broke a pack, and 60% losses did), so it takes heavier losses now.
const MORALE_MIN_PACK := 3
const MORALE_LOSS := 0.75
const LEADERLESS_LOSS := 0.5
const FEAR_TIME := 2.5
## Bosses shrug off stuns in half the time.
const BOSS_STUN_SCALE := 0.5
const FEAR_SPEED := 1.15
## Hit and run (definition.skirmish): how long and how fast it gets away after an attack.
const SKIRMISH_TIME := 0.6
const SKIRMISH_SPEED := 1.25
const HURRY_SPEED := 0.4
## Out of sight and at least this far from every contestant (past the outdoor view, FogOfWar.OUTDOOR_VISION_RADIUS), an
## idle enemy stands still and costs nothing: on the big campaign maps 60-90 of them ambled about where nobody could see.
const SLEEP_RANGE := 640.0
## Only on maps with at least this many cells (the open campaign levels have 10,000 to 23,000, a season floor about
## 5,000): a season's few enemies are cheap, and its balance and bot seeds were tuned with everyone moving.
const SLEEP_MAP_CELLS := 10000

var _asleep := false

## Standing frozen in light (freeze_in_light) since the last frame.
var _light_frozen := false
var definition: EnemyDefinition
var world: Node2D
var map: ArenaMap
## Wave enemies always hunt; floor packs wait until they perceive a player.
var always_aggro: bool = false
## Members of the same pack wake up together.
var pack_id: int = -1
var ai: AI = AI.IDLE
var target: Node2D = null
## Time since this enemy last noticed a contestant (seconds; 999: a long time ago). Hits that land
## within EnemyBase.AMBUSH_GRACE of being seen still count as ambushes, so a melee sneak-in gets
## its free swings even though the blow itself woke them.
var _aware_for: float = 999.0
## How long the current wind-up lasts (fixed when it starts, so an opener stays short).
var _wind_up: float = 0.5
## An opener (definition.opener_telegraph) is only an ambush this soon after noticing someone.
const OPENER_WINDOW := 1.5
var _opener_used := false
var attack_hitbox: Hitbox
## 0..1, driven by the fog of war; enemies outside the players' vision fade out.
var fog_visibility: float = 1.0
## Stable id from the floor plan ("pack:member" or "boss"), so a resumed floor can skip the dead.
var spawn_key: String = ""
## Outgoing damage multiplier from the season's difficulty ramp.
var damage_scale: float = 1.0
## Enemy level (0 = unlevelled, e.g. arena waves) and its gap to the floor's depth (see EnemyLevel).
var level: int = 0
var level_gap: int = 0
## Pack size at spawn (morale), its leader (null: leaderless) and whether this enemy leads it.
var pack_size: int = 1
var leader: EnemyBase = null
var is_leader: bool = false
## Raised from a corpse by an Inhuman Resources rep (low XP, no loot, little hype).
var is_ghoul: bool = false
## Hatched by a generator with `spawns` (a Wasp Nest): no loot, little hype, not a ghoul.
var is_brood: bool = false
## Killed by a blow that landed before it noticed anyone (StealthRules.unseen_bonus).
var killed_unseen: bool = false
## Set the first time it notices a contestant (Clean Exit pays only for enemies that never did).
var ever_alerted: bool = false
var aura_active: bool = false
var _aura_timer := 0.0
var _fled := false

var _hurry_time := 0.0
## Which way a skirmisher leaves, relative to straight away from its target.
var _skirmish_turn := 0.0
var _state_time: float = 0.0
var _attack_cooldown: float = 0.0
var _path := PackedVector2Array()
var _path_index: int = 0
var _repath_timer: float = 0.0
var _home := Vector2.ZERO
var _wander_goal := Vector2.INF
var _wander_wait: float = 0.0
var _wander_time: float = 0.0
var _seen_reported := false
var _last_seen := Vector2.INF
var _search_time := 0.0
## Seconds left in which this enemy can't notice anyone (a Smoke Bomb's cloud).
var _blind_time := 0.0
## Player attacks that keep a tab on one enemy (HitEffects): how often its pockets were picked, the Pressure Point
## monk's points, and how long a contestant's animals favour it.
var times_picked := 0
var _pressure := 0
var _pressure_left := 0.0
var _mark_left := 0.0
## Reeling from a hit (Stagger): seconds left, how long it was, which way it was knocked, and how long it stands firmer.
var _stagger_left := 0.0
var _stagger_time := 0.0
var _stagger_dir := Vector2.ZERO
var _steady_left := 0.0
var _last_damage_type: StringName = &"physical"
## Set when the definition has a sprite sheet (ActorSprite); otherwise the script draws the body.
var sprite: ActorSprite


func setup(p_definition: EnemyDefinition, p_world: Node2D, p_map: ArenaMap, p_position: Vector2) -> void:
	definition = p_definition
	world = p_world
	map = p_map
	position = p_position


func _ready() -> void:
	add_to_group("enemies")
	body_radius = definition.body_radius
	_setup_actor(definition.to_stats(), Faction.ENEMY, body_radius + 2.0, Vector2(0, -body_radius))
	collision_layer = Layers.ENEMIES
	collision_mask = Layers.WORLD | Layers.PITS | Layers.ENEMIES | Layers.PROPS | Layers.DOORS
	attack_hitbox = Hitbox.new()
	attack_hitbox.name = "AttackHitbox"
	add_child(attack_hitbox)
	attack_hitbox.setup(Faction.ENEMY, 9.0)
	attack_hitbox.origin_node = self
	_home = position
	_wander_wait = Rng.stream(&"ai").randf_range(0.0, WANDER_PAUSE.y)
	add_child(EnemyStatus.new())
	add_child(OcclusionSilhouette.new().setup(self, Color(1.0, 0.45, 0.35), 16.0 * maxf(1.0, body_radius / 6.0), body_radius + 1.0))
	var fog := get_tree().get_first_node_in_group("fog_of_war") as FogOfWar
	if fog and not fog.is_world_position_visible(global_position):
		fog_visibility = 0.0
	modulate.a = fog_visibility
	EventBus.noise_emitted.connect(_on_noise)
	if definition.sprite != &"":
		sprite = ActorSprite.create(definition.sprite)
		if sprite:
			sprite.scale = Vector2.ONE * (body_radius / sprite.painted_radius())
			add_child(sprite)
			_update_sprite(0.0)


## True while it hasn't noticed anyone for long enough for a hit to count as an ambush (see
## Combat.apply_hit). A fresh "!" (alert) counts as unaware.
func is_aware() -> bool:
	return target != null and _aware_for >= AMBUSH_GRACE


## True once the players have had a clear look at this enemy (the minimap only shows known enemies).
func was_seen() -> bool:
	return _seen_reported


func is_searching() -> bool:
	return target == null and _search_time > 0.0


## Hunting or searching (a target, or the "?" look-around): what HUD, minimap and debug read. Unlike
## is_aware() it is true from the first frame of the "!".
func is_hunting() -> bool:
	return target != null or _search_time > 0.0


func set_level(p_level: int, p_gap: int) -> void:
	level = p_level
	level_gap = p_gap


## "Lv 4 Unpaid Intern" (just the name when unlevelled).
func title() -> String:
	var name_ := definition.display_name + (", Team Lead" if is_leader else "")
	return ("Lv %d %s" % [level, name_]) if level > 0 else name_


## Promotes this enemy to pack leader (call after scale_for_depth).
func make_leader() -> void:
	is_leader = true
	stats.remove_modifiers_from(&"leader")
	stats.add_modifier(Modifier.new(StatBlock.MAX_HEALTH, Modifier.Kind.MORE, LEADER_HEALTH, &"leader"))
	health.set_max(int(stats.get_value(StatBlock.MAX_HEALTH)), true)
	damage_scale *= LEADER_DAMAGE
	if not has_node("PackMark"):
		add_child(PackMark.new())


func is_fleeing() -> bool:
	return ai == AI.FLEE


## Pure morale rule (unit tested): does a pack this size with this many left (and maybe its leader
## gone) break?
static func morale_breaks(p_pack_size: int, alive: int, leader_lost: bool) -> bool:
	if p_pack_size < MORALE_MIN_PACK or alive <= 0:
		return false
	var lost := float(p_pack_size - alive) / float(p_pack_size)
	return lost >= (LEADERLESS_LOSS if leader_lost else MORALE_LOSS) - 0.001


## Runs from the nearest contestant for FEAR_TIME (interrupts any attack). Once per enemy.
func panic() -> void:
	if _fled or is_leader or always_aggro or not is_alive() or definition.behavior == &"boss":
		return
	_fled = true
	attack_hitbox.deactivate()
	_set_ai(AI.FLEE)
	if not has_node("PackMark"):
		add_child(PackMark.new())
	if world:
		world.add_child(FloatingText.new().setup(global_position + Vector2(0, -22), "PANIC!", Color(0.6, 0.85, 1.0), 9, 1.0))
	EventBus.enemy_feared.emit(self)


## Difficulty ramp (call after the enemy is in the tree): more health and harder hits per depth.
func scale_for_depth(health_mult: float, damage_mult: float) -> void:
	stats.remove_modifiers_from(&"depth")
	stats.add_modifier(Modifier.new(StatBlock.MAX_HEALTH, Modifier.Kind.MORE, health_mult - 1.0, &"depth"))
	health.set_max(int(stats.get_value(StatBlock.MAX_HEALTH)), true)
	damage_scale = damage_mult


## Nearest living player that may be targeted (contestants in a Green Room are off limits).
func _nearest_target() -> Node2D:
	var best: Node2D = null
	var best_d := INF
	for p in PlayerRegistry.get_alive_players():
		var pc := p as PlayerCharacter
		if pc and pc.safe:
			continue
		var d := global_position.distance_squared_to(p.global_position)
		if d < best_d:
			best_d = d
			best = p
	return best


## Wakes this enemy (and its pack) and points it at the nearest player.
func alert(propagate: bool = true) -> void:
	if target != null or not is_alive() or _blind_time > 0.0:
		return
	target = _nearest_target()
	if target == null:
		return
	ever_alerted = true
	_aware_for = 0.0
	_opener_used = false
	add_child(AlertMark.new())
	EventBus.enemy_alerted.emit(self, target)
	if propagate and pack_id >= 0:
		for node in get_tree().get_nodes_in_group("enemies"):
			var mate := node as EnemyBase
			# Only packmates that hadn't noticed anyone yet: a blow that wakes a packmate still
			# counts as its ambush hit (Combat.apply_hit), whatever woke this enemy.
			if mate and mate != self and mate.pack_id == pack_id and mate.target == null and mate.is_alive():
				mate.alert(false)


func can_see(point: Vector2) -> bool:
	if map == null:
		return true
	var mask := SIGHT_MASK
	if global_position.distance_to(point) > COVER_SEE_RANGE:
		mask |= Layers.COVER
	return map.has_line_of_sight(global_position + EYE_HEIGHT, point + EYE_HEIGHT, 0.0, mask)


func _on_noise(position_: Vector2, radius: float, source: Node) -> void:
	if target != null or not is_alive() or not (source is PlayerCharacter):
		return
	var d := global_position.distance_to(position_)
	if d <= radius and (d <= NOISE_THROUGH_WALLS or can_see(position_)):
		alert()
		raise_alarm()


func _on_damaged(result: DamageResult) -> void:
	if result.killed and (result.unaware or not is_aware()):
		killed_unseen = true
	super(result)
	_last_damage_type = result.damage_type
	_blind_time = 0.0
	alert()
	if not result.killed:
		_take_stagger(result)


## Shouts after spotting a contestant first-hand (StealthRules.alarm_radius, e.g. Gravemark): unaware
## enemies in range that can see the shouter wake with their packs. They don't shout again, so one
## alarm wakes a neighbourhood, not the floor.
func raise_alarm() -> void:
	if StealthRules.alarm_radius <= 0.0 or target == null or not is_alive() or always_aggro:
		return
	var woke := 0
	for node in get_tree().get_nodes_in_group("enemies"):
		var mate := node as EnemyBase
		if mate == null or mate == self or mate.target != null or not mate.is_alive():
			continue
		if global_position.distance_to(mate.global_position) <= StealthRules.alarm_radius and mate.can_see(global_position):
			mate.alert()
			woke += 1
	if woke > 0 and world:
		world.add_child(FloatingText.new().setup(global_position + Vector2(0, -26), "ALARM!", Color(1.0, 0.4, 0.3), 8, 0.9))


## Goes to look at a spot (a fresh death) without waking: the "?" search, then back home.
func investigate(point: Vector2) -> void:
	if target != null or always_aggro or not is_alive():
		return
	_last_seen = point
	_search_time = SEARCH_TIME


## Knocked off its stride: a hard enough hit breaks off whatever it was doing. Pools and burns (no shove) don't.
func _take_stagger(result: DamageResult) -> void:
	var shove := result.knockback.length()
	# A short hold (Flurry's pin) gives way to a proper throw; anything longer just goes on.
	var thrown := is_stunned() and _stun_time <= Stagger.TIME_MAX and shove >= Stagger.KNOCKBACK
	if shove < 1.0 or (is_stunned() and not thrown):
		return
	var firm := Stagger.poise(definition, is_leader)
	if _steady_left > 0.0:
		firm *= Stagger.STEADY
	if ai == AI.ATTACK:
		firm *= Stagger.COMMITTED
	var time := Stagger.seconds(Stagger.power(shove, result.amount, health.max_health, result.is_crit, result.stagger), firm)
	if time <= _stagger_left:
		return
	if thrown:
		time = maxf(time, _stun_time)
		_stun_time = 0.0
		_refresh_status_modifiers()
	if ai == AI.TELEGRAPH:
		# A lost wind-up only has to be started again.
		_break_off()
		_set_ai(AI.CHASE)
		_attack_cooldown = maxf(_attack_cooldown, time + REEL_REST)
	elif ai == AI.ATTACK:
		_break_off()
	_stagger_left = time
	_stagger_time = time
	_stagger_dir = result.knockback.normalized()
	_steady_left = Stagger.STEADY_TIME + time


func is_staggered() -> bool:
	return _stagger_left > 0.0


## Reeling: thrown back off its feet, then upright again; the shove carries it.
func _reel(delta: float) -> void:
	_stagger_left -= delta
	velocity = _tick_knockback(delta)
	move_and_slide()
	if sprite:
		var k := 1.0 - clampf(_stagger_left / _stagger_time, 0.0, 1.0)
		# Quick to go over, slower to come back; harder hits throw it further.
		var over := k / REEL_PEAK if k < REEL_PEAK else 1.0 - smoothstep(REEL_PEAK, 1.0, k)
		var force := _stagger_time / Stagger.TIME_MAX
		var way := _stagger_dir.x if absf(_stagger_dir.x) > 0.2 else (0.5 if sprite.flip_h else -0.5)
		sprite.set_facing(facing)
		sprite.show_progress(&"hurt", 0.0)
		_place_body(Vector2(0, -REEL_HOP * force * sin(minf(k * 2.0, 1.0) * PI)), signf(way) * lerpf(0.5, 1.0, absf(way)) * REEL_TURN * (0.5 + 0.5 * force) * over)
		sprite.set_flash(0.0 if _flash <= 0.0 else (1.0 if _flash > FLASH_TIME - FLASH_WHITE else FLASH_THIN))
		sprite.show_status(self)
	_redraw_if_needed()


const REEL_REST := 0.15
const REEL_PEAK := 0.25
const REEL_TURN := 0.5
const REEL_HOP := 6.0


func is_telegraphing() -> bool:
	return ai == AI.TELEGRAPH


func telegraph_progress() -> float:
	return clampf(_state_time / maxf(_wind_up, 0.001), 0.0, 1.0) if ai == AI.TELEGRAPH else 0.0


## Area this enemy's pending attack will cover: {position, radius} or {} (used by bots and UI).
func danger_zone() -> Dictionary:
	return {}


var _drew_live := true


func _physics_process(delta: float) -> void:
	if ai == AI.DEAD:
		_state_time += delta
		var k := clampf(_state_time / DEATH_TIME, 0.0, 1.0)
		if sprite:
			# The death animation plays out, and the corpse keeps its last frame.
			modulate.a = fog_visibility
			sprite.set_flash(0.0)
			sprite.show_progress(&"death", k)
		else:
			modulate.a = (1.0 - k) * fog_visibility
			scale = Vector2(1.0 + k * 0.4, 1.0 - k * 0.6)
		if k >= 1.0:
			Corpse.spawn(self, _last_damage_type)
			queue_free()
		return

	_state_time += delta
	_attack_cooldown -= delta
	_tick_tabs(delta)
	if _hurry_time > 0.0:
		_hurry_time -= delta
		if _hurry_time <= 0.0:
			stats.remove_modifiers_from(&"whistle")
	if _aware_for < 999.0:
		_aware_for = minf(_aware_for + delta, 999.0)
	modulate.a = fog_visibility
	if not _seen_reported and fog_visibility >= 0.99:
		_seen_reported = true
		EventBus.enemy_seen.emit(self)
	_tick_flash(delta)
	_asleep = _may_sleep()
	if _asleep:
		return
	if is_stunned():
		# Stunned (a finisher): frozen in place, knockback still carries it.
		velocity = _tick_knockback(delta)
		move_and_slide()
		if sprite:
			sprite.set_facing(facing)
			sprite.show_progress(&"hurt", 0.0)
			sprite.set_flash(1.0 if _flash > 0.0 else 0.0)
		_redraw_if_needed()
		return
	_steady_left = maxf(0.0, _steady_left - delta)
	if _stagger_left > 0.0:
		_reel(delta)
		return
	if _frozen_by_light():
		velocity = _tick_knockback(delta)
		move_and_slide()
		if sprite:
			sprite.set_facing(facing)
			sprite.show_progress(&"idle", 0.0)
			sprite.set_flash(1.0 if _flash > 0.0 else 0.0)
		_redraw_if_needed()
		return
	_acquire_target()
	_aura_timer -= delta
	if _aura_timer <= 0.0:
		_aura_timer = AURA_INTERVAL
		_refresh_aura()

	var desired := Vector2.ZERO
	match ai:
		AI.IDLE:
			if target:
				_set_ai(AI.CHASE)
			elif _search_time > 0.0:
				desired = _search(delta)
			else:
				desired = _wander(delta)
		AI.CHASE:
			if target == null:
				_set_ai(AI.IDLE)
			else:
				desired = _chase(delta)
		AI.TELEGRAPH:
			if _state_time >= _wind_up:
				_set_ai(AI.ATTACK)
		AI.ATTACK:
			desired = _attack_update(delta)
			if _state_time >= _attack_duration():
				_end_attack()
				_attack_cooldown = _cooldown_after_attack()
				_set_ai(AI.RECOVER)
		AI.RECOVER:
			desired = _recover_update(delta)
			if _state_time >= _recover_duration():
				_set_ai(AI.CHASE)
		AI.FLEE:
			desired = _flee()
			if _state_time >= FEAR_TIME:
				_set_ai(AI.CHASE if target else AI.IDLE)

	velocity = Tuning.iso(desired) + _tick_knockback(delta)
	move_and_slide()
	if sprite:
		_update_sprite(delta)
	_redraw_if_needed()


## Too far away to matter this frame (SLEEP_RANGE).
func is_asleep() -> bool:
	return _asleep


## Nothing going on (not hunting, searching, shoved or stunned), hidden by the fog, and nobody near.
func _may_sleep() -> bool:
	if ai != AI.IDLE or target != null or always_aggro or fog_visibility > 0.0 or _search_time > 0.0 or _blind_time > 0.0 \
			or is_stunned() or _knockback != Vector2.ZERO:
		return false
	if map == null or map.layout.width * map.layout.height < SLEEP_MAP_CELLS:
		return false
	for p in PlayerRegistry.get_alive_players():
		if global_position.distance_squared_to(p.global_position) < SLEEP_RANGE * SLEEP_RANGE:
			return false
	return true


## Redraws only while the drawing changes (plus once after, to clear a marker): a crowd of enemies
## that all redrew every frame cost more than everything else on screen.
func _redraw_if_needed() -> void:
	var wanted := _wants_redraw()
	if wanted or _drew_live:
		queue_redraw()
	_drew_live = wanted


## True while _draw changes from frame to frame: code-drawn bodies always, sprites only for the
## attack markers.
func _wants_redraw() -> bool:
	return sprite == null or ai == AI.TELEGRAPH or ai == AI.ATTACK


## Sprite animation from the AI state: the wind-up coils over the telegraph and heats up until the blow, the
## attack is timed by the attack, the recovery is spent looking beaten; run when moving, idle otherwise.
func _update_sprite(delta: float) -> void:
	sprite.set_facing(facing)
	match ai:
		AI.TELEGRAPH:
			_show_windup(delta)
		AI.ATTACK:
			_show_attack(delta)
		_:
			var moving := velocity.length_squared() > 64.0
			sprite.play(&"run" if moving else (_spent if ai == AI.RECOVER and sprite.has_anim(_spent) else &"idle"))
			sprite.advance(delta)
	if _flash > 0.0 and ai in [AI.IDLE, AI.CHASE, AI.RECOVER]:
		sprite.show_progress(&"hurt", 0.0)
	_place_body(_body_offset())
	# White for a frame or two, then thin enough to see what hit it (HitFx draws the mark on the body).
	sprite.set_flash(0.0 if _flash <= 0.0 else (1.0 if _flash > FLASH_TIME - FLASH_WHITE else FLASH_THIN))
	var heat := _heat()
	if heat > 0:
		sprite.set_tint(HEAT_TINTS[heat], HEAT_AMOUNTS[heat])
	else:
		sprite.show_status(self)


## The wind-up's glow, in a few steps (each change is a shader write): warm, red, and white-hot just before the blow.
const HEAT_STEPS: Array[float] = [0.3, 0.55, 0.75]
const HEAT_LAST := 0.09
const HEAT_TINTS: Array[Color] = [Color.WHITE, Color(1.0, 0.5, 0.2), Color(1.0, 0.32, 0.18), Color(1.0, 0.22, 0.15), Color(1.0, 0.93, 0.75)]
const HEAT_AMOUNTS: Array[float] = [0.0, 0.18, 0.32, 0.45, 0.5]
## This attack's animations: the main ones, or the alt_style's own (set as the wind-up starts).
var _coil := &"windup"
var _swing := &"attack"
var _spent := &"recover"


## How hot the wind-up runs: 0 (not at all) to 4 (now).
func _heat() -> int:
	if ai != AI.TELEGRAPH or not Settings.show_telegraphs():
		return 0
	if _wind_up - _state_time <= HEAT_LAST:
		return 4
	var k := telegraph_progress()
	return 3 if k >= HEAT_STEPS[2] else (2 if k >= HEAT_STEPS[1] else (1 if k >= HEAT_STEPS[0] else 0))


func _show_windup(delta: float) -> void:
	if sprite.has_anim(_spent):
		# Quick into the coil, then held: the last frame is the one that says "now".
		sprite.show_progress(_coil, sqrt(telegraph_progress()))
	else:
		sprite.play(_coil)
		sprite.advance(delta)


## True while the attack about to start (or going on) is the definition's alt_style.
func _uses_alt() -> bool:
	return false


## Where the body is, relative to the feet: drawn back over the wind-up, shivering at the end of it.
func _body_offset() -> Vector2:
	if ai != AI.TELEGRAPH:
		return Vector2.ZERO
	var k := telegraph_progress()
	var back := -facing * COIL_BACK * k * k
	return back + Vector2(0.6 if int(_state_time * 40.0) % 2 == 0 else -0.6, 0.0) if k > 0.7 else back


const COIL_BACK := 3.0


func _place_body(at: Vector2, turn: float = 0.0) -> void:
	if sprite.position != at:
		sprite.position = at
	if sprite.rotation != turn:
		sprite.rotation = turn


## Drops the target and searches the last known spot while unable to notice anyone for `blind` seconds
## (Smoke Bomb). Bosses and always-aggro enemies ignore it.
func lose_track(blind: float) -> void:
	if always_aggro or definition.behavior == &"boss" or not is_alive():
		return
	_blind_time = maxf(_blind_time, blind)
	if target != null:
		target = null
		_search_time = SEARCH_TIME


## Adds pressure points (they fade together after `seconds` without a new one); returns how many there are now.
func press(points: int, seconds: float) -> int:
	_pressure = maxi(0, _pressure + points)
	if points > 0:
		_pressure_left = seconds
	return _pressure


func pressure() -> int:
	return _pressure


## Beasts go for this one first (Pack Shot).
func mark(seconds: float) -> void:
	_mark_left = maxf(_mark_left, seconds)


func is_marked() -> bool:
	return _mark_left > 0.0


func _tick_tabs(delta: float) -> void:
	_mark_left = maxf(0.0, _mark_left - delta)
	if _pressure > 0:
		_pressure_left -= delta
		if _pressure_left <= 0.0:
			_pressure = 0


func _acquire_target() -> void:
	if _blind_time > 0.0:
		_blind_time -= get_physics_process_delta_time()
		target = null
		return
	var nearest := _nearest_target()
	if nearest == null:
		if target != null and not always_aggro:
			_search_time = SEARCH_TIME
		target = null
		return
	if always_aggro or target != null:
		target = nearest
		_last_seen = target.global_position
		return
	var notice := definition.aggro_radius * (SEARCH_NOTICE_FACTOR if _search_time > 0.0 else 1.0)
	var pc := nearest as PlayerCharacter
	if pc and pc.is_sneaking():
		notice *= PlayerCharacter.SNEAK_DETECTION_FACTOR
	notice *= LightMap.notice_factor(nearest.global_position)
	if global_position.distance_to(nearest.global_position) <= notice and can_see(nearest.global_position):
		_search_time = 0.0
		alert()
		raise_alarm()


## Lost the target (it went into a Green Room): head for the last place it was seen and wait there.
## Seeing a contestant inside (through an open door) keeps the search going.
func _search(delta: float) -> Vector2:
	_search_time -= delta
	var watched := _visible_safe_player()
	if watched:
		_search_time = SEARCH_TIME
	if _last_seen == Vector2.INF or global_position.distance_to(_last_seen) < 10.0:
		if watched:
			facing = (watched.global_position - global_position).normalized()
		return Vector2.ZERO
	facing = (_last_seen - global_position).normalized()
	return _steer_to(_last_seen, delta) * SEARCH_SPEED_FACTOR


func _visible_safe_player() -> Node2D:
	var reach := definition.aggro_radius * SEARCH_NOTICE_FACTOR
	for p in PlayerRegistry.get_alive_players():
		var pc := p as PlayerCharacter
		if pc and pc.safe and global_position.distance_to(pc.global_position) <= reach and can_see(pc.global_position):
			return pc
	return null


## Idle ambling: walk to a random nearby point around home, pause, repeat. Only straight, clear moves.
## An enemy that lost its target far from home (e.g. at a Green Room door) walks back first.
func _wander(delta: float) -> Vector2:
	if always_aggro or map == null:
		return Vector2.ZERO
	if global_position.distance_to(_home) > WANDER_RADIUS * 2.0:
		facing = (_home - global_position).normalized()
		return _steer_to(_home, delta) * 0.6
	if _wander_wait > 0.0:
		_wander_wait -= delta
		return Vector2.ZERO
	_wander_time += delta
	if _wander_goal == Vector2.INF:
		_wander_goal = _pick_wander_goal()
		_wander_time = 0.0
		if _wander_goal == Vector2.INF:
			_wander_wait = WANDER_PAUSE.x
			return Vector2.ZERO
	var to_goal := _wander_goal - global_position
	if to_goal.length() < 4.0 or _wander_time > WANDER_GIVE_UP:
		_wander_goal = Vector2.INF
		_wander_wait = Rng.stream(&"ai").randf_range(WANDER_PAUSE.x, WANDER_PAUSE.y)
		return Vector2.ZERO
	facing = to_goal.normalized()
	return facing * stats.get_value(StatBlock.MOVE_SPEED) * WANDER_SPEED_FACTOR


func _pick_wander_goal() -> Vector2:
	var rng := Rng.stream(&"ai")
	for i in 6:
		var p := _home + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(12.0, WANDER_RADIUS)
		var cell := map.world_to_cell(p)
		if map.layout.is_walkable(cell) and not map.layout.is_door(cell) and not GreenRoom.is_safe(get_tree(), p) \
				and map.has_line_of_sight(global_position, p, body_radius, Layers.WORLD | Layers.PITS | Layers.PROPS):
			return p
	return Vector2.INF


## A stun drops any wind-up or swing in progress (it recovers once the stun wears off). Bosses take
## half the time.
func _on_stunned() -> void:
	if definition and definition.behavior == &"boss":
		_stun_time *= BOSS_STUN_SCALE
	if _stagger_left > 0.0:
		_stagger_left = 0.0
		if sprite:
			_place_body(Vector2.ZERO)
	if ai in [AI.TELEGRAPH, AI.ATTACK]:
		_break_off()


## Drops the wind-up or swing in progress and has to recover from it.
func _break_off() -> void:
	attack_hitbox.deactivate()
	_set_ai(AI.RECOVER)


func _set_ai(new_state: AI) -> void:
	ai = new_state
	_state_time = 0.0
	match new_state:
		AI.TELEGRAPH:
			_wind_up = _telegraph_duration()
			if definition and definition.opener_telegraph >= 0.0 and not _opener_used and _aware_for <= OPENER_WINDOW:
				_wind_up = minf(_wind_up, definition.opener_telegraph)
			_opener_used = true
			var alt := _uses_alt() and sprite != null and sprite.has_anim(&"windup_alt")
			_coil = &"windup_alt" if alt else &"windup"
			_swing = &"attack_alt" if alt else &"attack"
			_spent = &"recover_alt" if alt else &"recover"
			_begin_telegraph()
			EventBus.enemy_winding_up.emit(self)
		AI.ATTACK:
			_skirmish_turn = Rng.stream(&"ai").randf_range(-0.7, 0.7) if definition.skirmish else 0.0
			_begin_attack()
			EventBus.enemy_attacked.emit(self)


## Movement toward a goal: direct when there is line of sight, otherwise along an A* path.
func _steer_to(goal: Vector2, delta: float) -> Vector2:
	var speed := stats.get_value(StatBlock.MOVE_SPEED)
	if map == null or map.has_line_of_sight(global_position, goal, body_radius, Layers.WORLD | Layers.PITS | Layers.DOORS | Layers.PROPS):
		return (goal - global_position).normalized() * speed
	_repath_timer -= delta
	if _repath_timer <= 0.0 or _path_index >= _path.size():
		_path = map.find_path(global_position, goal, false)
		_path_index = 1
		_repath_timer = REPATH_INTERVAL
	while _path_index < _path.size() and global_position.distance_to(_path[_path_index]) < 6.0:
		_path_index += 1
	var next := _path[_path_index] if _path_index < _path.size() else goal
	return (next - global_position).normalized() * speed


## The Topiary Hound's statue game (EnemyDefinition.freeze_in_light): in bright light, while a
## contestant is facing it, it stops dead, dropping any wind-up or swing; turn away (or leave it in the
## dark) and it comes for you, and it rustles when it moves again.
func _frozen_by_light() -> bool:
	if definition == null or definition.freeze_in_light <= 0.0 or LightMap.current == null or LightMap.current.darkness <= 0.0:
		return false
	var frozen := LightMap.light_at_world(global_position) >= definition.freeze_in_light and _watched()
	if frozen and not _light_frozen:
		if ai == AI.ATTACK:
			_end_attack()
		if ai == AI.TELEGRAPH or ai == AI.ATTACK:
			_set_ai(AI.RECOVER)
	elif not frozen and _light_frozen and fog_visibility > 0.5:
		get_parent().add_child(FloatingText.new().setup(global_position + Vector2(0, -14), "rustle", Color(0.55, 0.8, 0.5), 6, 0.6))
	_light_frozen = frozen
	return frozen


## True while a living contestant nearby is facing this enemy (the statue game: look away and it moves).
func _watched() -> bool:
	for p in PlayerRegistry.get_alive_players():
		var pc := p as PlayerCharacter
		if pc == null:
			continue
		var to_me := global_position - pc.global_position
		if to_me.length_squared() > WATCH_RANGE * WATCH_RANGE:
			continue
		if to_me.length_squared() < 1.0 or pc.facing.normalized().dot(to_me.normalized()) >= WATCH_DOT:
			return true
	return false


func _on_died() -> void:
	if _stagger_left > 0.0 and sprite:
		_place_body(Vector2.ZERO)
	ai = AI.DEAD
	_state_time = 0.0
	attack_hitbox.deactivate()
	remove_from_group("enemies")
	collision_layer = 0
	collision_mask = 0
	hurtbox.set_deferred("monitorable", false)
	_alert_witnesses()
	_shake_morale()


## A pack mate died: if the pack breaks, the survivors run.
func _shake_morale() -> void:
	if pack_id < 0 or pack_size < MORALE_MIN_PACK:
		return
	var mates: Array[EnemyBase] = []
	for node in get_tree().get_nodes_in_group("enemies"):
		var mate := node as EnemyBase
		if mate and mate.pack_id == pack_id and mate.is_alive():
			mates.append(mate)
	if not morale_breaks(pack_size, mates.size(), is_leader):
		return
	for mate in mates:
		mate.panic()


func _flee() -> Vector2:
	var threat := _nearest_target()
	if threat == null:
		return Vector2.ZERO
	var away := (global_position - threat.global_position).normalized()
	facing = -away
	return away * stats.get_value(StatBlock.MOVE_SPEED) * FEAR_SPEED


## Pack mates near a living leader move faster and hit harder (gold ring at their feet).
func _refresh_aura() -> void:
	var on := not is_leader and leader != null and is_instance_valid(leader) and leader.is_alive() \
		and global_position.distance_to(leader.global_position) <= AURA_RADIUS
	if on == aura_active:
		return
	aura_active = on
	stats.remove_modifiers_from(&"aura")
	if on:
		stats.add_modifier(Modifier.new(StatBlock.MOVE_SPEED, Modifier.Kind.MORE, AURA_SPEED, &"aura"))
		if not has_node("PackMark"):
			add_child(PackMark.new())


func _alert_witnesses() -> void:
	var here := global_position
	for node in get_tree().get_nodes_in_group("enemies"):
		var mate := node as EnemyBase
		if mate == null or not is_instance_valid(mate) or mate.target != null:
			continue
		var d := mate.global_position.distance_to(here)
		if d <= INVESTIGATE_RADIUS and (d <= NOISE_THROUGH_WALLS or mate.can_see(here)):
			mate.investigate(here)


# --- Hooks for subclasses ---

func _telegraph_duration() -> float:
	return definition.telegraph_time


func _attack_duration() -> float:
	return definition.attack_time


func _cooldown_after_attack() -> float:
	return definition.attack_cooldown


func _recover_duration() -> float:
	return definition.recover_time


func _chase(_delta: float) -> Vector2:
	return Vector2.ZERO


func _begin_telegraph() -> void:
	pass


func _begin_attack() -> void:
	pass


func _attack_update(_delta: float) -> Vector2:
	return Vector2.ZERO


func _end_attack() -> void:
	attack_hitbox.deactivate()


## Hit and run (definition.skirmish): the recovery is spent leaving.
func _recover_update(_delta: float) -> Vector2:
	if not definition.skirmish or not is_instance_valid(target) or _state_time > SKIRMISH_TIME:
		return Vector2.ZERO
	var away := (global_position - target.global_position).normalized().rotated(_skirmish_turn)
	facing = away
	return away * stats.get_value(StatBlock.MOVE_SPEED) * SKIRMISH_SPEED


## The swing's animation while attacking.
func _show_attack(_delta: float) -> void:
	sprite.show_progress(_swing, _state_time / maxf(0.01, _attack_duration()))


## A straight shot of this enemy's own (spitters, and slams that shed splinters).
func _shoot(dir: Vector2, spec: DamageSpec, params: Dictionary) -> void:
	var full := {"speed": 170.0, "range": definition.attack_range + 40.0, "radius": 4.0, "style": "bolt", "thing": definition.shot}
	full.merge(params, true)
	world.add_child(SkillProjectile.new().setup(Faction.ENEMY, global_position, dir, spec, full, definition.color.lightened(0.3)))


## A pack leader's whistle: this one moves faster for a while and stops waiting for its turn.
func hurry(seconds: float) -> void:
	stats.remove_modifiers_from(&"whistle")
	stats.add_modifier(Modifier.new(StatBlock.MOVE_SPEED, Modifier.Kind.MORE, HURRY_SPEED, &"whistle"))
	_hurry_time = seconds
	_attack_cooldown = minf(_attack_cooldown, 0.0)


func is_hurried() -> bool:
	return _hurry_time > 0.0


func _make_spec() -> DamageSpec:
	var spec := DamageSpec.new(definition.damage * damage_scale * (AURA_DAMAGE if aura_active else 1.0), definition.knockback)
	spec.source = self
	spec.damage_type = definition.damage_type
	spec.hitstop = 0.05
	spec.shake = 1.5
	return spec


## The damage type of the last hit taken (the killing blow's, once dead): the corpse and the System AI's
## taste for fire (Announcer "burn_kill") read it.
func last_damage_type() -> StringName:
	return _last_damage_type
