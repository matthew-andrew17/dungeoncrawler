class_name Grunt
extends EnemyBase
## Melee rank and file. Chases, telegraphs (red flash + ground marker), attacks, recovers. How it
## attacks is its definition's style (EnemyDefinition.MELEE_STYLES):
##  - lunge: one dash along a marked lane (Unpaid Intern).
##  - double: two shorter lunges, re-aiming between them (Shift Supervisor, Period Footman).
##  - cleave: plants its feet and sweeps a wide area in front (Method Actor, Brooding Cousin).
##  - slam: a ground-pound around itself after a longer wind-up (Middle Manager).
##  - pounce: marks a landing circle where you stand, then leaps onto it (Pipe Rat).
##  - spin: winds up, then whirls after you for a second, hitting all around (Drain Unblocker).
##  - flurry: three short, light jabs, re-aiming before each (Seasonal Temp).
##  - charge: a long run down a marked lane; a wall at the end of it dazes it (Tusked Boar, Method Actor).
##  - latch: a lunge that holds on and chews until it's hit or shaken off (Sink Lamprey).
##  - skid: a long slide that slows down as it goes and leaves the floor wet (Wet Floor Sign).
##  - vortex: a spin that sucks you in (Dust Devil).
##  - overrun: a full wind-up that comes to nothing, another, then a double lunge (The 1712 Foreman).
##  - whistle: hurries the pack (Hobgoblin Foreman, Huntsman; an alt_style, only with a pack to hurry).
##  - rebound: a long ride along a marked line that bounces off walls (Access Control Officer).
##  - backswing, snip, chops, lash, quake, shatter, fissure, reel: planted routines of one or more beats
##    (MeleePattern says what hurts, where and when).
## A definition with an alt_style uses it every alt_every'th attack.
## A buried grunt (definition.buried) lies in the floor as a mound until it notices someone.

const LUNGE_SPEED := 230.0
## Each half of a double lunge covers this share of a full lunge's time.
const DOUBLE_SHARE := 0.6
const CLEAVE_REACH := 30.0
const CLEAVE_RADIUS := 22.0
const SLAM_RADIUS := 30.0
## Slams and cleaves stand still, so they get a longer, fairer wind-up.
const PLANTED_TELEGRAPH := 1.3
const POUNCE_RANGE := 120.0
const POUNCE_RADIUS := 18.0
const POUNCE_HEIGHT := 16.0
## Time spent on the ground after landing (the hit window).
const POUNCE_LAND := 0.14
const SPIN_RADIUS := 18.0
const SPIN_TIME := 1.1
## The whirl re-arms its hitbox this often, for this share of a hit each time.
const SPIN_TICK := 0.35
const SPIN_DAMAGE := 0.5
const SPIN_SPEED := 0.55
## Each flurry jab: this share of attack_time, of a hit's damage, and of a lunge's speed.
const FLURRY_SHARE := 0.55
const FLURRY_DAMAGE := 0.6
const FLURRY_SPEED := 0.6
const RISE_TIME := 0.3
const CHARGE_REACH := 120.0
const CHARGE_SPEED := 235.0
const CHARGE_TIME := 0.62
## Dazed this long after running into something solid: the opening you earn by standing in front of it.
const CHARGE_DAZE := 1.3
const REBOUND_REACH := 130.0
const REBOUND_SPEED := 215.0
## How far one ride goes, bounces included, and how many walls it comes back off.
const REBOUND_LENGTH := 270.0
const REBOUND_BOUNCES := 2
## Having done the whole route and hit nobody else's shins: turning the thing round takes a moment.
const REBOUND_DIZZY := 0.6
const LATCH_TIME := 1.7
const LATCH_TICK := 0.5
const LATCH_DAMAGE := 0.4
const LATCH_SLOW := 0.3
## Further than this from its dinner (a dodge) and it has let go.
const LATCH_BREAK := 24.0
const SKID_REACH := 78.0
const SKID_SPEED := 260.0
const SKID_TIME := 0.62
const SLICK_TIME := 4.0
const VORTEX_PULL := 42.0
const VORTEX_RADIUS := 74.0
const WHISTLE_REACH := 150.0
const WHISTLE_TIME := 3.0
const SHARD_DAMAGE := 0.4
## The statue game (EnemyDefinition.freeze_in_light, the Topiary Hound): while the target is facing it, a
## hound circles out to its side and back instead of walking into the stare (they surround you); once
## the target looks away it rushes in this much faster. Playtest 2026-12-16: freezing alone left them
## harmless unless they already had you surrounded.
const STALK_ANGLE := 1.9
const STALK_DISTANCE := 46.0
const STALK_RUSH := 1.4

var _lunge_dir := Vector2.RIGHT
## Double lunge: which half we're in (0, 1).
var _half := 0
var _landing := Vector2.ZERO
var _jump_from := Vector2.ZERO
var _landed := false
var _spin_tick := 0.0
var _risen := false
var _rise := 0.0


## Which attack comes next: its own style, or every alt_every'th time the other one.
var _attacks := 0
## A MeleePattern in progress: per beat, where it was aimed from and along (world), and whether it has landed.
var _beats: Array[Dictionary] = []
var _latched: Node2D = null
var _latch_tick := 0.0
var _stalled := false
## A rebound's route: where the ride starts and turns (world), and which leg it's on.
var _route := PackedVector2Array()
var _leg := 0


func style() -> StringName:
	if definition == null:
		return &"lunge"
	if definition.alt_style != &"" and _attacks % definition.alt_every == definition.alt_every - 1 \
			and (definition.alt_style != &"whistle" or ai == AI.TELEGRAPH or ai == AI.ATTACK or not _pack_to_hurry().is_empty()):
		return definition.alt_style
	return definition.style()


## Which blow of the attack this is (EventBus.enemy_attacked comes once for each): a double's second lunge, a
## pounce's landing, a routine's later beats.
func attack_beat() -> int:
	if not _beats.is_empty():
		return maxi(_beats.filter(func(b: Dictionary) -> bool: return float(b.landed) >= 0.0).size() - 1, 0)
	return 1 if _landed else _half


func _ready() -> void:
	super()
	attack_hitbox.hit_landed.connect(_on_attack_landed)


## How close it gets before it starts its wind-up.
func _reach() -> float:
	var reach := definition.attack_range
	match style():
		&"slam": return minf(reach, SLAM_RADIUS * 0.8)
		&"cleave": return minf(reach, CLEAVE_REACH + CLEAVE_RADIUS * 0.6)
		&"spin", &"vortex": return minf(reach, SPIN_RADIUS + 14.0)
		&"charge": return CHARGE_REACH
		&"skid": return SKID_REACH
		&"rebound": return REBOUND_REACH
		&"whistle": return WHISTLE_REACH
	return float(MeleePattern.REACH.get(style(), reach))


## Runs and hooks need the whole way clear, not just a line of sight.
func _has_clear_shot() -> bool:
	if style() in [&"charge", &"skid", &"rebound"]:
		return map.has_line_of_sight(global_position, target.global_position, body_radius, Layers.WORLD | Layers.PITS | Layers.PROPS | Layers.DOORS)
	return map.has_line_of_sight(global_position, target.global_position, 0.0)


func _chase(delta: float) -> Vector2:
	var to_target := target.global_position - global_position
	facing = to_target.normalized()
	if to_target.length() <= _reach() and _attack_cooldown <= 0.0 and _has_clear_shot():
		_set_ai(AI.TELEGRAPH)
		return Vector2.ZERO
	if definition and definition.freeze_in_light > 0.0:
		return _stalk(delta)
	return _steer_to(target.global_position, delta)


## The statue game's hunt: watched, flank (each hound picks a side by its spawn key, so a pack splits round
## you); unwatched, rush.
func _stalk(delta: float) -> Vector2:
	var pc := target as PlayerCharacter
	if pc == null:
		return _steer_to(target.global_position, delta)
	var to_me := global_position - pc.global_position
	var watched := to_me.length_squared() <= WATCH_RANGE * WATCH_RANGE and to_me.length_squared() > 1.0 \
		and pc.facing.normalized().dot(to_me.normalized()) >= WATCH_DOT
	if not watched:
		return _steer_to(target.global_position, delta) * STALK_RUSH
	var side := 1.0 if absi(hash(spawn_key)) % 2 == 0 else -1.0
	var flank := pc.global_position + pc.facing.normalized().rotated(STALK_ANGLE * side) * STALK_DISTANCE
	if map and not map.layout.is_walkable(map.world_to_cell(flank)):
		flank = pc.global_position + pc.facing.normalized().rotated(-STALK_ANGLE * side) * STALK_DISTANCE
	return _steer_to(flank, delta)


func _telegraph_duration() -> float:
	match style():
		&"slam", &"cleave", &"spin", &"vortex": return definition.telegraph_time * PLANTED_TELEGRAPH
		&"overrun": return definition.telegraph_time * 2.0
	return definition.telegraph_time


## Overrunning work: the first deadline comes and goes, and it all starts again.
func telegraph_progress() -> float:
	if ai == AI.ATTACK and MeleePattern.has(style()):
		var next := _next_beat()
		return clampf(1.0 - (float(MeleePattern.beats(style())[next].at) - _state_time) / 0.5, 0.0, 1.0) if next >= 0 else 0.0
	var k := super()
	return fmod(k * 2.0, 1.0) if style() == &"overrun" and k < 1.0 else k


## A routine is still a threat between its beats.
func is_telegraphing() -> bool:
	return super() or (ai == AI.ATTACK and MeleePattern.has(style()) and _next_beat() >= 0)


## Lunges per attack (double, flurry) and the time each one takes.
func _hits() -> int:
	match style():
		&"double", &"overrun": return 2
		&"flurry": return 3
	return 1


func _segment() -> float:
	match style():
		&"double", &"overrun": return definition.attack_time * DOUBLE_SHARE
		&"flurry": return definition.attack_time * FLURRY_SHARE
	return definition.attack_time


func _lunge_speed() -> float:
	return LUNGE_SPEED * (FLURRY_SPEED if style() == &"flurry" else 1.0)


func _attack_duration() -> float:
	match style():
		&"double", &"flurry", &"overrun": return _segment() * _hits()
		&"slam", &"cleave": return 0.15
		&"pounce": return definition.attack_time + POUNCE_LAND
		&"spin", &"vortex": return SPIN_TIME
		&"charge": return CHARGE_TIME
		&"skid": return SKID_TIME
		&"rebound": return REBOUND_LENGTH / REBOUND_SPEED + 0.1
		&"latch": return LATCH_TIME if _latched != null else definition.attack_time
		&"whistle": return 0.3
	if MeleePattern.has(style()):
		return MeleePattern.duration(style())
	return definition.attack_time


func _begin_telegraph() -> void:
	_stalled = false
	_beats.clear()
	if target:
		_lunge_dir = (target.global_position - global_position).normalized()
		facing = _lunge_dir
		if style() == &"pounce":
			_landing = global_position + (target.global_position - global_position).limit_length(POUNCE_RANGE)
			if not map.layout.is_walkable(map.world_to_cell(_landing)):
				_landing = target.global_position
		elif style() == &"rebound":
			_plan_route()
	if MeleePattern.has(style()):
		for b: Dictionary in MeleePattern.beats(style()):
			_beats.append({"from": global_position, "aim": _lunge_dir, "locked": not b.get("re_aim", false), "landed": -1.0})
		attack_hitbox.position = Vector2(0, -3)
		attack_hitbox.set_radius(MeleePattern.extent(style()) + 14.0)


func _begin_attack() -> void:
	_half = 0
	_landed = false
	_spin_tick = 0.0
	_jump_from = global_position
	_latched = null
	if MeleePattern.has(style()):
		return
	attack_hitbox.set_radius(9.0)
	var spec := _make_spec()
	match style():
		&"slam":
			attack_hitbox.position = Vector2(0, -3)
			attack_hitbox.set_radius(SLAM_RADIUS)
			spec.shake = 3.0
			_dust(SLAM_RADIUS)
		&"cleave":
			attack_hitbox.position = _lunge_dir * CLEAVE_REACH + Vector2(0, -5)
			attack_hitbox.set_radius(CLEAVE_RADIUS)
			spec.shake = 2.0
			MobFx.sweep(self, definition.strike, _lunge_dir, CLEAVE_REACH + CLEAVE_RADIUS * 0.7, 1.3, definition.color)
		&"pounce":
			return
		&"whistle":
			_whistle()
			return
		&"charge":
			spec.shake = 3.0
			spec.knockback *= 1.3
			attack_hitbox.position = _lunge_dir * 6.0 + Vector2(0, -5)
			attack_hitbox.set_radius(body_radius + 5.0)
			_show_jab()
		&"rebound":
			_leg = 0
			spec.shake = 2.5
			_ride_hitbox()
		&"spin", &"vortex":
			attack_hitbox.position = Vector2(0, -3)
			attack_hitbox.set_radius(SPIN_RADIUS)
			spec.amount *= SPIN_DAMAGE
		_:
			attack_hitbox.position = _lunge_dir * 6.0 + Vector2(0, -5)
			if style() == &"flurry":
				spec.amount *= FLURRY_DAMAGE
			_show_jab()
	attack_hitbox.activate(spec)


func _attack_update(delta: float) -> Vector2:
	if MeleePattern.has(style()):
		return _pattern_update()
	match style():
		&"whistle":
			return Vector2.ZERO
		&"charge":
			_kick_up(delta)
			return _charge_update()
		&"rebound":
			_kick_up(delta)
			return _rebound_update()
		&"latch":
			return _latch_update(delta)
		&"skid":
			# Fast off the mark, and then it just keeps sliding.
			_kick_up(delta)
			return _lunge_dir * SKID_SPEED * pow(maxf(0.0, 1.0 - _state_time / SKID_TIME), 1.4)
		&"vortex":
			_drag_in(delta)
			return _spin_update()
		&"slam", &"cleave":
			return Vector2.ZERO
		&"pounce":
			return _pounce_update()
		&"spin":
			return _spin_update()
		&"double", &"flurry", &"overrun":
			var segment := mini(int(_state_time / _segment()), _hits() - 1)
			if segment > _half:
				_half = segment
				if is_instance_valid(target):
					_lunge_dir = (target.global_position - global_position).normalized()
					facing = _lunge_dir
				attack_hitbox.position = _lunge_dir * 6.0 + Vector2(0, -5)
				var spec := _make_spec()
				if style() == &"flurry":
					spec.amount *= FLURRY_DAMAGE
				attack_hitbox.activate(spec)
				_show_jab()
				EventBus.enemy_attacked.emit(self)
	return _lunge_dir * _lunge_speed()


func _end_attack() -> void:
	super()
	var was := style()
	attack_hitbox.set_radius(9.0)
	_latched = null
	_beats.clear()
	_attacks += 1
	if definition.pool_slow > 0.0 and EnemyDefinition.SLICK_STYLES.has(was):
		_leave_slick(was)
	if sprite:
		sprite.position.y = 0.0


func _on_stunned() -> void:
	super()
	_beats.clear()
	_latched = null


# --- planted routines (MeleePattern) ---

## The beat that lands next, or -1.
func _next_beat() -> int:
	for i in _beats.size():
		if float(_beats[i].landed) < 0.0:
			return i
	return -1


func _pattern_update() -> Vector2:
	var list := MeleePattern.beats(style())
	var next := _next_beat()
	if next < 0:
		return Vector2.ZERO
	var beat: Dictionary = list[next]
	if _state_time < float(beat.at):
		# Between beats: some walk after you first, then plant their feet and aim.
		if bool(_beats[next].locked):
			return Vector2.ZERO
		var walk: float = beat.get("step", 0.0)
		var left := float(beat.at) - _state_time
		if is_instance_valid(target):
			_lunge_dir = (target.global_position - global_position).normalized()
			facing = _lunge_dir
			if walk > 0.0 and left > BEAT_PLANT and global_position.distance_to(target.global_position) > float(beat.out):
				return _lunge_dir * walk
		_beats[next].from = global_position
		_beats[next].aim = _lunge_dir
		_beats[next].locked = true
		return Vector2.ZERO
	_strike(next, beat)
	return Vector2.ZERO


## Time a re-aimed beat stands marked before it lands.
const BEAT_PLANT := 0.38


func _strike(index: int, beat: Dictionary) -> void:
	var mark: Dictionary = _beats[index]
	mark.landed = _state_time
	_show_beat(index, beat, mark)
	var spec := _make_spec()
	spec.amount *= float(beat.share)
	spec.shake = 2.5
	attack_hitbox.spec = spec
	for area in attack_hitbox.get_overlapping_areas():
		var hurtbox := area as Hurtbox
		if hurtbox == null or hurtbox.faction == faction:
			continue
		var body := hurtbox.get_parent() as Node2D
		var at := body.global_position if body else hurtbox.global_position
		if not MeleePattern.hits(beat, mark.aim, at - (mark.from as Vector2)) or attack_hitbox._is_covered(hurtbox):
			continue
		if beat.get("pull", false):
			spec.knockback = 0.0
		if Combat.apply_hit(attack_hitbox, hurtbox) != null and beat.get("pull", false) and body is Actor:
			# Just enough of a yank to land at its feet (knockback slows at KNOCKBACK_FRICTION).
			var gap := maxf(0.0, at.distance_to(global_position) - body_radius - 12.0)
			(body as Actor).apply_knockback((global_position - at).normalized() * sqrt(2.0 * KNOCKBACK_FRICTION * gap))
	for i in int(beat.get("shards", 0)):
		var shard := _make_spec()
		shard.amount *= SHARD_DAMAGE
		_shoot((mark.aim as Vector2).rotated(TAU * (i + 0.5) / float(beat.shards)), shard, {"speed": 120.0, "range": 95.0, "style": "shard"})
	if index > 0:
		EventBus.enemy_attacked.emit(self)


## A beat's picture where the routine has no drawing of its own in _draw_strike.
func _show_beat(index: int, beat: Dictionary, mark: Dictionary) -> void:
	var aim: Vector2 = (mark.aim as Vector2).rotated(float(beat.angles[0]))
	match style():
		&"backswing":
			MobFx.sweep(self, definition.strike, aim, float(beat.r), float(beat.half), definition.color, 1.0 if index == 0 else -1.0)
		&"chops":
			MobFx.sweep(self, definition.strike, aim, float(beat.out) + 8.0, 0.7, definition.color, 1.0 if index % 2 == 0 else -1.0)
			MobFx.slam(world, &"stone", mark.from + aim * float(beat.out), float(beat.r), definition.color)
		&"reel":
			if beat.kind != &"lane":
				MobFx.sweep(self, definition.strike, aim, 34.0, 1.4, definition.color, -1.0)
		&"quake", &"shatter":
			if beat.kind == &"disc":
				MobFx.slam(world, definition.strike, mark.from, float(beat.r), definition.color)


# --- the ones that move ---

func _charge_update() -> Vector2:
	if _state_time > 0.08:
		for i in get_slide_collision_count():
			var hit := get_slide_collision(i)
			if hit.get_collider() is Actor or hit.get_normal().dot(_lunge_dir) > -0.4:
				continue
			_end_attack()
			_attack_cooldown = _cooldown_after_attack()
			_set_ai(AI.RECOVER)
			_dust(body_radius + 4.0)
			GameFeel.shake(2.0)
			apply_status({"stun_time": CHARGE_DAZE}, self)
			return Vector2.ZERO
	return _lunge_dir * CHARGE_SPEED


## Works out the whole ride before it starts, so the marker is exactly what happens: straight at the target,
## then off whatever it meets.
func _plan_route() -> void:
	_leg = 0
	_route = PackedVector2Array([global_position])
	var space := get_world_2d().direct_space_state
	var circle := CircleShape2D.new()
	circle.radius = body_radius
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = circle
	query.collision_mask = Layers.WORLD | Layers.PITS | Layers.PROPS | Layers.DOORS
	query.margin = 0.5
	var at := global_position
	var way := _lunge_dir
	var left := REBOUND_LENGTH
	for bounce in REBOUND_BOUNCES + 1:
		query.transform = Transform2D(0.0, at)
		query.motion = way * left
		var clear := space.cast_motion(query)
		var run: float = left * clear[0]
		at += way * run
		_route.append(at)
		left -= run
		if clear[0] >= 1.0 or left < 20.0:
			break
		# The wall it met, from a hair further on.
		query.transform = Transform2D(0.0, at + way * 2.0)
		query.motion = Vector2.ZERO
		var wall := space.get_rest_info(query)
		if wall.is_empty() or (wall.normal as Vector2).dot(way) > -0.05:
			break
		way = way.bounce(wall.normal)
		at += (wall.normal as Vector2) * 0.6


func _ride_hitbox() -> void:
	attack_hitbox.position = _lunge_dir * 5.0 + Vector2(0, -5)
	attack_hitbox.set_radius(body_radius + 4.0)


## Along the route, corner to corner; every wall re-arms it.
func _rebound_update() -> Vector2:
	if _leg + 1 >= _route.size():
		return Vector2.ZERO
	var step := REBOUND_SPEED * get_physics_process_delta_time()
	if global_position.distance_to(_route[_leg + 1]) <= step:
		_leg += 1
		if _leg + 1 >= _route.size():
			_state_time = _attack_duration()
			apply_status({"stun_time": REBOUND_DIZZY}, self)
			return Vector2.ZERO
		_lunge_dir = (_route[_leg + 1] - _route[_leg]).normalized()
		facing = _lunge_dir
		_ride_hitbox()
		var spec := _make_spec()
		spec.shake = 2.5
		attack_hitbox.activate(spec)
		_dust(body_radius + 3.0)
	var v := (_route[_leg + 1] - global_position).normalized() * REBOUND_SPEED
	return Vector2(v.x, v.y / Tuning.vertical_speed_factor)


func _on_attack_landed(hurtbox: Hurtbox, _result: DamageResult) -> void:
	if ai == AI.ATTACK and style() == &"latch" and _latched == null and hurtbox.get_parent() is Actor:
		_latched = hurtbox.get_parent() as Node2D
		_latch_tick = 0.0
		_state_time = 0.0


## Holding on: it goes where its dinner goes, biting, until it's hit, shaken off or full.
func _latch_update(delta: float) -> Vector2:
	if _latched == null:
		return _lunge_dir * _lunge_speed()
	if not is_instance_valid(_latched) or not (_latched as Actor).is_alive() \
			or _latched.global_position.distance_to(global_position) > body_radius + LATCH_BREAK:
		_let_go()
		return Vector2.ZERO
	var to := _latched.global_position - global_position
	facing = to.normalized()
	_latch_tick += delta
	if _latch_tick >= LATCH_TICK:
		_latch_tick -= LATCH_TICK
		var spec := _make_spec()
		spec.amount *= LATCH_DAMAGE
		spec.knockback = 0.0
		spec.shake = 0.5
		spec.hitstop = 0.0
		spec.status = {"slow": LATCH_SLOW, "slow_time": LATCH_TICK + 0.1}
		attack_hitbox.position = Vector2(0, -5)
		attack_hitbox.activate(spec)
		EventBus.enemy_attacked.emit(self)
	var gap := to.length() - (body_radius + 5.0)
	return to.normalized() * clampf(gap * 14.0, -60.0, 130.0)


func _let_go() -> void:
	_latched = null
	_state_time = LATCH_TIME


func _on_damaged(result: DamageResult) -> void:
	super(result)
	if _latched != null and is_alive():
		_let_go()


## The air goes with it, and you're in the air.
func _drag_in(delta: float) -> void:
	for p in PlayerRegistry.get_alive_players():
		var pc := p as PlayerCharacter
		if pc == null or pc.safe or pc.health.is_invulnerable():
			continue
		var to_me := global_position - pc.global_position
		if to_me.length() < VORTEX_RADIUS and to_me.length() > body_radius + 6.0 and map.has_line_of_sight(global_position, pc.global_position, 0.0):
			pc.move_and_collide(to_me.normalized() * VORTEX_PULL * delta)


## Pack mates that would hurry if it whistled.
func _pack_to_hurry() -> Array[Grunt]:
	var out: Array[Grunt] = []
	if pack_id < 0:
		return out
	for node in get_tree().get_nodes_in_group("enemies"):
		var mate := node as Grunt
		if mate and mate != self and mate.pack_id == pack_id and mate.is_alive() and mate.target != null \
				and mate.global_position.distance_to(global_position) <= WHISTLE_REACH:
			out.append(mate)
	return out


func _whistle() -> void:
	for mate in _pack_to_hurry():
		mate.hurry(WHISTLE_TIME)
	AuraFx.make(self, &"roar", Color(1.0, 0.85, 0.4))


## What it leaves on the floor where it landed: no damage, but slow going.
func _leave_slick(was: StringName) -> void:
	var radius := SLAM_RADIUS * 0.8 if was == &"slam" else 15.0
	var spec := DamageSpec.new(0.0, 0.0)
	spec.source = self
	spec.status = {"slow": definition.pool_slow, "slow_time": 0.5}
	var slick := SkillZone.new().setup(Faction.ENEMY, global_position, PackedVector2Array(), radius, SLICK_TIME, 0.3, spec,
		Color(0.5, 0.72, 0.85) if was == &"skid" else definition.color.darkened(0.25))
	slick.status_only = true
	SkillZone.ground_layer(world).add_child(slick)


## In the air until attack_time, then a landing hit around the marked spot.
func _pounce_update() -> Vector2:
	var air := definition.attack_time
	if _state_time < air:
		var k := _state_time / air
		if sprite:
			sprite.position.y = -sin(k * PI) * POUNCE_HEIGHT
		var v := (_landing - _jump_from) / air
		return Vector2(v.x, v.y / Tuning.vertical_speed_factor)
	if not _landed:
		_landed = true
		if sprite:
			sprite.position.y = 0.0
		var spec := _make_spec()
		spec.shake = 3.0
		attack_hitbox.position = Vector2(0, -3)
		attack_hitbox.set_radius(POUNCE_RADIUS)
		attack_hitbox.activate(spec)
		_dust(POUNCE_RADIUS)
		EventBus.enemy_attacked.emit(self)
	return Vector2.ZERO


## A slow, travelling whirl that re-arms its hitbox every SPIN_TICK.
func _spin_update() -> Vector2:
	_spin_tick += get_physics_process_delta_time()
	if _spin_tick >= SPIN_TICK:
		_spin_tick -= SPIN_TICK
		var spec := _make_spec()
		spec.amount *= SPIN_DAMAGE
		attack_hitbox.activate(spec)
	facing = Vector2.from_angle(_state_time * 18.0)
	if not is_instance_valid(target):
		return Vector2.ZERO
	var to_target := target.global_position - global_position
	return to_target.normalized() * stats.get_value(StatBlock.MOVE_SPEED) * SPIN_SPEED


func lunge_length() -> float:
	return _lunge_speed() * _segment() + 10.0


func danger_zone() -> Dictionary:
	if MeleePattern.has(style()):
		var next := maxi(_next_beat(), 0)
		if _beats.is_empty():
			return {}
		var from: Vector2 = _beats[next].from if _beats[next].locked else global_position
		var toward := target.global_position - from if is_instance_valid(target) else _lunge_dir
		var zone := MeleePattern.zone(MeleePattern.beats(style())[next], _beats[next].aim, toward)
		zone.position = (zone.position as Vector2) + from
		return zone
	match style():
		&"whistle":
			return {}
		&"charge", &"skid":
			var half := _run_length() * 0.5
			return {"position": global_position + _lunge_dir * half, "radius": half + 6.0, "dir": _lunge_dir}
		&"rebound":
			return _ride_danger()
		&"vortex":
			return {"position": global_position, "radius": VORTEX_RADIUS * 0.7}
		&"slam":
			return {"position": global_position, "radius": SLAM_RADIUS + 4.0}
		&"pounce":
			return {"position": _landing, "radius": POUNCE_RADIUS + 4.0}
		&"spin":
			return {"position": global_position, "radius": SPIN_RADIUS + 12.0}
		&"cleave":
			return {"position": global_position + _lunge_dir * CLEAVE_REACH, "radius": CLEAVE_RADIUS + 4.0}
		&"double", &"flurry", &"overrun":
			# Later jabs re-aim, so warn about everything within two lunges.
			return {"position": global_position + _lunge_dir * lunge_length() * 0.5, "radius": lunge_length() + 6.0}
	return {"position": global_position + _lunge_dir * lunge_length() * 0.5, "radius": lunge_length() * 0.5 + 6.0}


## The leg still to be ridden that passes closest to the target, as a lane to step out of.
func _ride_danger() -> Dictionary:
	var out := {}
	var best := INF
	for i in range(_leg, _route.size() - 1):
		var a := global_position if i == _leg and ai == AI.ATTACK else _route[i]
		var b := _route[i + 1]
		var near := Geometry2D.get_closest_point_to_segment(target.global_position, a, b) if is_instance_valid(target) else a
		var d := near.distance_to(target.global_position) if is_instance_valid(target) else 0.0
		if d < best:
			best = d
			var half := minf(a.distance_to(b) * 0.5, 40.0)
			out = {"position": near, "radius": half + 6.0, "dir": (b - a).normalized()}
	return out


## How far a charge or a skid carries.
func _run_length() -> float:
	return CHARGE_SPEED * CHARGE_TIME if style() == &"charge" else SKID_SPEED * SKID_TIME / 2.4 + 8.0


## What a slam does to the floor, in its own material (look only).
func _dust(radius: float) -> void:
	if world:
		MobFx.slam(world, definition.strike, global_position, radius, definition.color)


## A thrust, a bite, a knock: what this one does up close.
func _show_jab() -> void:
	MobFx.jab(self, definition.strike, _lunge_dir, body_radius + 14.0, definition.color)


## Dirt off its feet (or its castors) while it runs.
func _kick_up(delta: float) -> void:
	_kick_left -= delta
	if _kick_left > 0.0 or world == null:
		return
	_kick_left = 0.05
	world.add_child(Puff.new().setup(global_position - _lunge_dir * body_radius, Color(0.72, 0.66, 0.56) if style() == &"charge" else Color(0.7, 0.88, 1.0)))


var _kick_left := 0.0


func _physics_process(delta: float) -> void:
	super(delta)
	if definition and definition.buried:
		_update_burial(delta)
	if ai == AI.TELEGRAPH and not _stalled and style() == &"overrun" and _state_time >= _wind_up * 0.5:
		_stalled = true
		world.add_child(FloatingText.new().setup(global_position + Vector2(0, -24), "two more weeks", Color(0.85, 0.85, 0.7), 7, 0.7))
		if is_instance_valid(target):
			_lunge_dir = (target.global_position - global_position).normalized()
			facing = _lunge_dir


func _wants_redraw() -> bool:
	return super() or is_buried() or _rise > 0.0


func is_buried() -> bool:
	return definition != null and definition.buried and not _risen


## Climbs out of the floor the moment it notices someone (or gets hit), and stays up.
func _update_burial(delta: float) -> void:
	if not _risen and (target != null or ever_alerted):
		_risen = true
		_rise = RISE_TIME
		MobFx.slam(world, &"stone", global_position, body_radius + 6.0, definition.color)
	_rise = maxf(0.0, _rise - delta)
	if sprite:
		sprite.visible = _risen
		sprite.position.y = 10.0 * _rise / RISE_TIME


func _wander(delta: float) -> Vector2:
	return Vector2.ZERO if is_buried() else super(delta)


## Each beat of a routine is its own swing: wind up again, then strike.
func _show_attack(delta: float) -> void:
	if style() == &"latch" and _latched != null:
		sprite.show_progress(&"attack", 0.35 + 0.3 * absf(sin(_latch_tick / LATCH_TICK * PI)))
		return
	if not MeleePattern.has(style()):
		super(delta)
		return
	var last := -1.0
	for b in _beats:
		last = maxf(last, float(b.landed))
	if last < 0.0 or (_state_time - last > MeleePattern.FOLLOW_THROUGH and _next_beat() >= 0):
		sprite.play(&"windup")
		sprite.advance(delta)
	else:
		sprite.show_progress(&"attack", (_state_time - last) / MeleePattern.FOLLOW_THROUGH)


func _draw() -> void:
	if MeleePattern.has(style()) and not _beats.is_empty():
		_draw_pattern()
	if ai == AI.TELEGRAPH and Settings.show_telegraphs():
		match style():
			&"slam": _draw_ring_marker(Vector2.ZERO, SLAM_RADIUS, telegraph_progress())
			&"cleave": _draw_cleave_marker(telegraph_progress())
			&"pounce": _draw_pounce_marker(_landing - global_position, telegraph_progress())
			&"spin": _draw_spin_marker(telegraph_progress())
			&"vortex": _draw_vortex(telegraph_progress())
			&"charge", &"skid": _draw_run_marker(telegraph_progress())
			&"rebound": _draw_route_marker(telegraph_progress())
			&"whistle": FastDraw.ring(self, Vector2.ZERO, 8.0 + 14.0 * telegraph_progress(), Color(1.0, 0.85, 0.4, 0.7), 1.0)
			&"double", &"flurry", &"overrun":
				_draw_lunge_marker(telegraph_progress())
				_draw_chevrons()
			_:
				if not MeleePattern.has(style()):
					_draw_lunge_marker(telegraph_progress())
	elif ai == AI.ATTACK and style() == &"rebound" and Settings.show_telegraphs():
		_draw_route_marker(1.0)
	elif ai == AI.ATTACK and style() == &"pounce" and not _landed:
		_draw_ring_marker(_landing - global_position, POUNCE_RADIUS, 1.0)
	elif ai == AI.ATTACK and style() == &"vortex":
		_draw_vortex(1.0)
	elif ai == AI.ATTACK and style() == &"spin":
		var a := _state_time * 18.0
		# What it's swinging, blurred: solid at the head, thinning behind.
		var tone: Color = MobFx.STRIKES.get(definition.strike, Color.WHITE)
		for i in 3:
			for j in 7:
				var back := a + TAU * i / 3.0 - j * 0.16
				var from := Vector2.from_angle(back) * Vector2(1, 0.75)
				PixelBrush.line(self, from * SPIN_RADIUS * 0.45 + Vector2(0, -4), from * SPIN_RADIUS + Vector2(0, -4), Color(tone.lightened(0.4) if j == 0 else tone, 0.9 - j * 0.12), 2)
		FastDraw.ring(self, Vector2(0, -4), SPIN_RADIUS, Color(1.0, 0.3, 0.2, 0.35), 1.0)
	if is_buried():
		_draw_mound()
		return
	_draw_shadow(body_radius + 1.0)
	if sprite:
		return
	# Bigger grunt-types (Shift Supervisor) draw scaled up.
	var s := body_radius / 6.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(s, s))
	var base := definition.color
	if ai == AI.TELEGRAPH and int(_state_time * 20.0) % 2 == 0 and Settings.show_telegraphs():
		base = Color(1.0, 0.25, 0.2)
	var body := _body_color(base)
	var hunch := 2.0 if ai == AI.TELEGRAPH else 0.0
	FastDraw.disc(self, Vector2(0, -6 + hunch * 0.5), 6.0, body)
	FastDraw.disc(self, Vector2(facing.x * 2.0, -12 + hunch), 4.0, body.lightened(0.1))
	FastDraw.disc(self, Vector2(facing.x * 3.5, -12.5 + hunch + facing.y), 1.0, Color.BLACK)
	# Lanyard badge: "INTERN" (unpaid, obviously).
	draw_line(Vector2(-2, -10), Vector2(0, -6), Color(0.2, 0.3, 0.9), 1.0)
	draw_line(Vector2(2, -10), Vector2(0, -6), Color(0.2, 0.3, 0.9), 1.0)
	draw_rect(Rect2(-2, -6, 4, 3), Color.WHITE)


func _draw_lunge_marker(progress: float) -> void:
	var length := lunge_length()
	var half_width := 7.0
	var side := _lunge_dir.orthogonal() * half_width
	var tip := _lunge_dir * length
	var points := PackedVector2Array([side, tip + side, tip - side, -side])
	draw_colored_polygon(points, Color(1.0, 0.15, 0.1, 0.15 + 0.3 * progress))
	var fill_tip := _lunge_dir * length * progress
	draw_colored_polygon(PackedVector2Array([side, fill_tip + side, fill_tip - side, -side]), Color(1.0, 0.2, 0.1, 0.35))
	draw_polyline(PackedVector2Array([side, tip + side, tip - side, -side, side]), Color(1.0, 0.3, 0.2, 0.9), 1.0)


## Every beat of a routine still to come, filling up to the moment it lands (the later ones dimmer), and the
## mark of each one that just has.
func _draw_pattern() -> void:
	var list := MeleePattern.beats(style())
	var now := _state_time - _wind_up if ai == AI.TELEGRAPH else _state_time
	if ai != AI.TELEGRAPH and ai != AI.ATTACK:
		return
	var next := _next_beat()
	for i in _beats.size():
		var mark: Dictionary = _beats[i]
		var beat: Dictionary = list[i]
		var from: Vector2 = (mark.from as Vector2) - global_position
		if float(mark.landed) >= 0.0:
			var k := (_state_time - float(mark.landed)) / STRIKE_FLASH
			if k < 1.0:
				_draw_strike(beat, from, mark.aim, k)
			continue
		if not mark.locked or not Settings.show_telegraphs():
			continue
		var lead := BEAT_PLANT if beat.get("re_aim", false) else _wind_up + float(beat.at)
		var p := clampf(1.0 - (float(beat.at) - now) / maxf(lead, 0.01), 0.0, 1.0)
		var dim := 1.0 if i == next or float(beat.at) - float(list[next].at) < 0.4 else 0.5
		if beat.kind == &"disc" or beat.kind == &"ring":
			var at: Vector2 = from + (mark.aim as Vector2) * float(beat.get("out", 0.0))
			if beat.kind == &"disc":
				_draw_ring_marker(at, float(beat.r), p, dim)
			else:
				var mid := (float(beat.r0) + float(beat.r)) * 0.5
				draw_arc(at, mid, 0.0, TAU, 40, Color(1.0, 0.15, 0.1, (0.12 + 0.3 * p) * dim), float(beat.r) - float(beat.r0))
				FastDraw.ring(self, at, float(beat.r), Color(1.0, 0.3, 0.2, 0.9 * dim), 1.0)
				FastDraw.ring(self, at, float(beat.r0), Color(1.0, 0.3, 0.2, 0.9 * dim), 1.0)
			continue
		draw_set_transform(from)
		for poly in MeleePattern.outlines(beat, mark.aim):
			draw_colored_polygon(poly, Color(1.0, 0.15, 0.1, (0.1 + 0.32 * p) * dim))
			poly.append(poly[0])
			draw_polyline(poly, Color(1.0, 0.3, 0.2, 0.9 * dim), 1.0)
		draw_set_transform(Vector2.ZERO)


const STRIKE_FLASH := 0.22

## What the blow looks like (k: 0 as it lands, 1 gone): each routine leaves its own mark.
func _draw_strike(beat: Dictionary, from: Vector2, aim: Vector2, k: float) -> void:
	var a := 1.0 - k
	match style():
		&"snip":
			# Two blades closing on the middle.
			for side: float in [-1.0, 1.0]:
				var d := aim.rotated(float(beat.half) * side * maxf(0.0, 1.0 - k * 2.5))
				PixelBrush.line(self, from + d * 10.0, from + d * float(beat.r), Color(0.25, 0.27, 0.32, a), 3)
				PixelBrush.line(self, from + d * 10.0, from + d * float(beat.r), Color(0.93, 0.95, 1.0, a), 1)
		&"lash":
			# Tape, cracking out to its full length and falling slack.
			for angle: float in beat.angles:
				var d := aim.rotated(angle)
				var last := from
				for i in 6:
					var t := (i + 1) / 6.0
					var p: Vector2 = from + d * float(beat.r) * t + d.orthogonal() * sin(t * 9.0 + k * 8.0) * 5.0 * k
					PixelBrush.line(self, last, p, Color(0.35, 0.04, 0.06, a), 4)
					PixelBrush.line(self, last, p, Color(0.85, 0.16, 0.16, a), 2)
					last = p
		&"fissure":
			# The crack it leaves, jagged, with grit jumping out of it.
			var at := from + aim * float(beat.out)
			var side := aim.orthogonal()
			var last := at - aim * float(beat.r)
			for i in 4:
				var p := at + aim * float(beat.r) * (-0.5 + 0.5 * i) + side * (3.0 if i % 2 == 0 else -3.0)
				PixelBrush.line(self, last, p, Color(0.08, 0.06, 0.08, a), 3)
				PixelBrush.dot(self, p + Vector2((i - 1.5) * 4.0, -14.0 * sin(k * PI)), Color(0.72, 0.68, 0.6, a), 2)
				last = p
		&"reel":
			if beat.kind == &"lane":
				# The line comes back faster than it went out.
				var tip := from + aim * float(beat.r) * (1.0 - k * 0.8) + Vector2(0, -6)
				PixelBrush.line(self, from + Vector2(0, -8), tip, Color(0.3, 0.22, 0.14), 1)
				PixelBrush.line(self, tip, tip + aim.rotated(2.3) * 6.0, Color(0.85, 0.87, 0.92), 2)
		&"quake", &"shatter":
			var r := float(beat.r)
			for i in 14:
				var d := Vector2.from_angle(TAU * i / 14.0 + 0.2)
				var at := from + d * r * (0.7 + 0.3 * k)
				PixelBrush.disc(self, at + Vector2(0, -8.0 * sin(k * PI)), 2.5 * a + 0.5, 2.0 * a + 0.5, Color(0.72, 0.66, 0.56, a))


## A long run: the lane, its fill, and arrowheads going the way it's going.
func _draw_run_marker(progress: float) -> void:
	var length := _run_length()
	var half := body_radius + 4.0
	var side := _lunge_dir.orthogonal() * half
	var tip := _lunge_dir * length
	draw_colored_polygon(PackedVector2Array([side, tip + side, tip - side, -side]), Color(1.0, 0.15, 0.1, 0.12 + 0.2 * progress))
	draw_polyline(PackedVector2Array([side, tip + side, tip - side, -side, side]), Color(1.0, 0.3, 0.2, 0.85), 1.0)
	for i in 4:
		var at := _lunge_dir * length * (0.2 + 0.22 * i)
		var lit := 0.9 if progress * 4.0 >= i else 0.25
		draw_polyline(PackedVector2Array([at - _lunge_dir * 5.0 + side * 0.6, at, at - _lunge_dir * 5.0 - side * 0.6]), Color(1.0, 0.6, 0.3, lit), 1.0)


## A rebound's whole route: a lane per leg (the later ones dimmer), a spark on every wall it comes off, and
## arrowheads that light up along it.
func _draw_route_marker(progress: float) -> void:
	var half := body_radius + 3.0
	var total := 0.0
	for i in _route.size() - 1:
		total += _route[i].distance_to(_route[i + 1])
	var gone := 0.0
	for i in _route.size() - 1:
		var length := _route[i].distance_to(_route[i + 1])
		if i >= _leg and length > 1.0:
			var a := _route[i] - global_position
			if ai == AI.ATTACK and i == _leg:
				a = Vector2.ZERO
			var b := _route[i + 1] - global_position
			var way := (_route[i + 1] - _route[i]) / length
			var side := way.orthogonal() * half
			var dim := 1.0 if i == _leg else 0.65
			draw_colored_polygon(PackedVector2Array([a + side, b + side, b - side, a - side]), Color(1.0, 0.15, 0.1, (0.12 + 0.2 * progress) * dim))
			draw_line(a + side, b + side, Color(1.0, 0.3, 0.2, 0.85 * dim), 1.0)
			draw_line(a - side, b - side, Color(1.0, 0.3, 0.2, 0.85 * dim), 1.0)
			var d := 22.0
			while d < length - 6.0:
				var at := _route[i] - global_position + way * d
				if ai != AI.ATTACK or at.dot(way) > 0.0:
					var lit := 0.9 if progress * total >= gone + d else 0.25
					draw_polyline(PackedVector2Array([at - way * 5.0 + side * 0.6, at, at - way * 5.0 - side * 0.6]), Color(1.0, 0.6, 0.3, lit), 1.0)
				d += 30.0
			if i + 2 < _route.size():
				FastDraw.ring(self, b, half, Color(1.0, 0.8, 0.4, 0.9), 1.0)
		gone += length


## Dust streaming inward along a spiral.
func _draw_vortex(strength: float) -> void:
	if ai == AI.TELEGRAPH:
		_draw_ring_marker(Vector2.ZERO, SPIN_RADIUS, strength)
	FastDraw.ring(self, Vector2.ZERO, VORTEX_RADIUS, Color(0.95, 0.88, 0.72, 0.7 * strength), 1.0)
	for i in 18:
		var t := fmod(_state_time * 1.3 + i * 0.37, 1.0)
		var r := lerpf(VORTEX_RADIUS, 8.0, t)
		var a := i * 2.4 + t * 4.5
		var at := Vector2.from_angle(a) * r
		var tail := at + Vector2.from_angle(a - 1.9) * (4.0 + 6.0 * t)
		PixelBrush.line(self, at, tail, Color(0.25, 0.2, 0.15, (0.2 + 0.4 * t) * strength), 3)
		PixelBrush.line(self, at, tail, Color(0.95, 0.88, 0.72, (0.35 + 0.6 * t) * strength), 1)


func _draw_ring_marker(center: Vector2, radius: float, progress: float, dim: float = 1.0) -> void:
	FastDraw.disc(self, center, radius, Color(1.0, 0.15, 0.1, (0.12 + 0.2 * progress) * dim))
	FastDraw.disc(self, center, radius * progress, Color(1.0, 0.2, 0.1, 0.25 * dim))
	FastDraw.ring(self, center, radius, Color(1.0, 0.3, 0.2, 0.9 * dim), 1.0)


## The sweep: the hit circle in front, with an arc showing the swing.
func _draw_cleave_marker(progress: float) -> void:
	var center := _lunge_dir * CLEAVE_REACH
	_draw_ring_marker(center, CLEAVE_RADIUS, progress)
	var base := _lunge_dir.angle()
	draw_arc(Vector2.ZERO, CLEAVE_REACH + CLEAVE_RADIUS * 0.5, base - 1.0, base + 1.0, 12, Color(1.0, 0.5, 0.3, 0.5 + 0.4 * progress), 1.0)


## The landing circle, with a dashed arc from here to there showing the leap.
func _draw_pounce_marker(at: Vector2, progress: float) -> void:
	_draw_ring_marker(at, POUNCE_RADIUS, progress)
	var steps := 8
	for i in steps:
		if i % 2 == 1:
			continue
		var k0 := float(i) / steps
		var k1 := float(i + 1) / steps
		var p0 := at * k0 + Vector2(0, -sin(k0 * PI) * POUNCE_HEIGHT)
		var p1 := at * k1 + Vector2(0, -sin(k1 * PI) * POUNCE_HEIGHT)
		draw_line(p0, p1, Color(1.0, 0.85, 0.4, 0.5 + 0.4 * progress), 1.0)


## The whirl's ring, with arcs that speed up as it winds up.
func _draw_spin_marker(progress: float) -> void:
	_draw_ring_marker(Vector2.ZERO, SPIN_RADIUS, progress)
	var a := _state_time * (4.0 + 14.0 * progress)
	for i in 2:
		draw_arc(Vector2(0, -4), SPIN_RADIUS + 3.0, a + PI * i, a + PI * i + 0.9, 8, Color(1.0, 0.85, 0.4, 0.4 + 0.5 * progress), 1.0)


## A disturbed patch of floor with a hand sticking out: something is down there.
func _draw_mound() -> void:
	var dirt := _body_color(Color(0.32, 0.26, 0.2))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	FastDraw.disc(self, Vector2.ZERO, body_radius + 4.0, dirt)
	FastDraw.disc(self, Vector2(-2, -2), body_radius, dirt.lightened(0.12))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var hand := _body_color(definition.color.lightened(0.2))
	var twitch := sin(_state_time * 3.0) * 0.6
	draw_line(Vector2(2, -1), Vector2(3 + twitch, -6), hand, 2.0)
	for i in 3:
		draw_line(Vector2(3 + twitch, -6), Vector2(2 + i + twitch * 1.5, -8.5), hand, 1.0)


## Arrowheads on a double lunge's or flurry's lane: one per hit.
func _draw_chevrons() -> void:
	var side := _lunge_dir.orthogonal() * 4.0
	var count := _hits()
	for i in count:
		var tip := _lunge_dir * (lunge_length() * (0.45 + 0.8 * i / float(count)))
		var back := tip - _lunge_dir * 5.0
		draw_polyline(PackedVector2Array([back + side, tip, back - side]), Color(1.0, 0.85, 0.4, 0.9), 1.0)
