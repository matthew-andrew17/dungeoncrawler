class_name Spitter
extends EnemyBase
## Ranged rank and file: keeps its distance, strafes, inflates (telegraph), then shoots. How is its
## definition's style (EnemyDefinition.RANGED_STYLES):
##  - lob: a glob that shows its landing marker for the whole flight (HR Rep, Script Doctor).
##  - fan: three straight shots in a spread (Reply-All Slinger).
##  - bolt: one fast straight shot down a lane marked during the wind-up (Grieving Governess).
##  - puddle: a lob that leaves a lingering pool (Sewer Spitter, Candle Acolyte).
##  - burst: a ring of slow shots in every direction, one aimed at you (Fatberg).
##  - ricochet: a bolt that bounces off two walls (Live-Wire Serpent).
##  - boomerang: three thrown pans that come back to the thrower (Copper-Pan Poltergeist).
##  - seeker: one slow light that follows you until it hits something or gives up (Marsh Wisp).
##  - volley: three lobs, one after another, at where you're heading (Scarecrow, The Scaffold).
##  - cluster: a lob that bursts into three smaller ones (Meatball Jelly, Dumbwaiter).
##  - firewall: a line of burning wax across your path (Candle Acolyte).
##  - spiral: a spray of shots while it turns (The Shredder).
##  - toll: two rings of sound rolling outward (Chapel Bell; ShockRing).
##  - weave: two shots that cross and re-cross (Display Moth).
##  - stitch: a row of shots swept from one side to the other (Loose Nail Gun).
##  - sinkhole: opens a hole under you that drags you in and then caves in (Sinkhole Ooze; Sinkhole).

const PREFERRED_MIN := 80.0
const PREFERRED_MAX := 140.0
const GLOB_FLIGHT := 0.75
const GLOB_RADIUS := 20.0
## Cover-aware repositioning: candidate firing spots on rings around the target.
const FIRING_RINGS: Array[float] = [100.0, 130.0, 75.0]
const FIRING_SAMPLES := 12
const FIRING_RETHINK := 0.6

var _strafe_sign := 1.0
var _strafe_timer := 0.0
var _firing_spot := Vector2.INF
var _firing_timer := 0.0
## Fan and bolt aim when the wind-up starts (so the marked lane is honest).
var _shot_dir := Vector2.RIGHT

const FAN_SPREAD := 0.32
const FAN_DAMAGE := 0.6
const SHOT_SPEED := {&"fan": 170.0, &"bolt": 260.0, &"burst": 105.0}
const BURST_SHOTS := 8
const BURST_DAMAGE := 0.5
const PUDDLE_TIME := 2.5
const PUDDLE_TICK := 0.6
const PUDDLE_DAMAGE := 0.25
## Styles that fire more than once: how many shots, how far apart, and the share of a hit each one deals.
const SERIES := {&"volley": [3, 0.32, 0.7], &"spiral": [16, 0.075, 0.5], &"toll": [2, 0.6, 0.8], &"stitch": [7, 0.075, 0.6]}
## Volleys lead a moving target by this many seconds, a little more with each lob.
const VOLLEY_LEAD := 0.35
const SPIRAL_TURN := 0.72
const STITCH_ARC := 0.55
const BOOMERANG_SPREAD := 0.45
const FIREWALL_STEP := 15.0
const FIREWALL_CELLS := 5
const FIREWALL_RADIUS := 11.0
const FIREWALL_TIME := 2.8
const FIREWALL_DAMAGE := 0.25

var _fired := 0
## Where the firewall goes down: its middle and the way it runs (fixed when the wind-up starts).
var _wall_at := Vector2.ZERO


func style() -> StringName:
	return definition.style() if definition else &"lob"


func _begin_telegraph() -> void:
	if target:
		_shot_dir = (target.global_position - global_position).normalized()
		_wall_at = target.global_position - _shot_dir * (0.0 if style() == &"sinkhole" else 12.0)


func _attack_duration() -> float:
	if SERIES.has(style()):
		return float(SERIES[style()][1]) * (int(SERIES[style()][0]) - 1) + 0.05
	return super()


func _attack_update(_delta: float) -> Vector2:
	if SERIES.has(style()):
		while _fired < int(SERIES[style()][0]) and _state_time >= float(SERIES[style()][1]) * _fired:
			_fire_next()
	return Vector2.ZERO


## The next shot of a series.
func _fire_next() -> void:
	var i := _fired
	_fired += 1
	var spec := _make_spec()
	spec.amount *= float(SERIES[style()][2])
	match style():
		&"volley":
			if not is_instance_valid(target):
				return
			var lead := (target as CharacterBody2D).velocity * VOLLEY_LEAD * (i + 1) if target is CharacterBody2D else Vector2.ZERO
			world.add_child(_lob_to(target.global_position + lead.limit_length(70.0), spec, GLOB_RADIUS * 0.85))
			if i > 0:
				EventBus.enemy_attacked.emit(self)
		&"spiral":
			_shoot(_shot_dir.rotated(SPIRAL_TURN * i), spec, {"speed": 115.0, "style": "page" if definition.family == &"paperwork" else "shard"})
		&"toll":
			world.add_child(ShockRing.new().setup(global_position, definition.attack_range, spec, definition.color.lightened(0.4)))
			if i > 0:
				EventBus.enemy_attacked.emit(self)
		&"stitch":
			var k := float(i) / (int(SERIES[&"stitch"][0]) - 1)
			_shoot(_shot_dir.rotated(lerpf(-STITCH_ARC, STITCH_ARC, k) * _strafe_sign), spec, {"speed": 210.0, "style": "shard", "radius": 3.0})


func _lob_to(at: Vector2, spec: DamageSpec, radius: float = GLOB_RADIUS) -> LobbedProjectile:
	var glob := LobbedProjectile.new().setup(Faction.ENEMY, global_position + Vector2(0, -1), at, GLOB_FLIGHT, radius, spec,
		definition.color.lightened(0.2))
	glob.thing = definition.shot
	return glob


## The spots a firewall burns on, relative to its middle, middle first; cut short where the floor ends.
func _wall_cells() -> PackedVector2Array:
	var out := PackedVector2Array([Vector2.ZERO])
	for side: float in [1.0, -1.0]:
		for i in range(1, FIREWALL_CELLS / 2 + 1):
			var o := _shot_dir.orthogonal() * side * FIREWALL_STEP * i
			if map and not map.layout.is_walkable(map.world_to_cell(_wall_at + o)):
				break
			out.append(o)
	return out


func _chase(delta: float) -> Vector2:
	var to_target := target.global_position - global_position
	var dist := to_target.length()
	facing = to_target.normalized()
	var has_los := map.has_line_of_sight(global_position, target.global_position, 0.0, Layers.WORLD)
	if has_los and dist <= definition.attack_range and _attack_cooldown <= 0.0:
		_set_ai(AI.TELEGRAPH)
		return Vector2.ZERO
	if not has_los:
		_firing_timer -= delta
		if _firing_timer <= 0.0:
			_firing_timer = FIRING_RETHINK
			_firing_spot = _find_firing_spot()
		var goal := _firing_spot if _firing_spot != Vector2.INF else target.global_position
		return _steer_to(goal, delta)
	_firing_timer = 0.0
	if dist > PREFERRED_MAX:
		return _steer_to(target.global_position, delta)
	var speed := stats.get_value(StatBlock.MOVE_SPEED)
	if dist < PREFERRED_MIN:
		return -facing * speed
	_strafe_timer -= delta
	if _strafe_timer <= 0.0:
		var rng := Rng.stream(&"ai")
		_strafe_sign = -_strafe_sign
		_strafe_timer = rng.randf_range(1.0, 2.0)
	return facing.orthogonal() * speed * 0.6 * _strafe_sign


## Nearest walkable spot (to us) with a clear shot at the target, or INF if none was found.
func _find_firing_spot() -> Vector2:
	var best := Vector2.INF
	var best_d := INF
	var base_angle := (global_position - target.global_position).angle()
	for ring in FIRING_RINGS:
		for i in FIRING_SAMPLES:
			var angle := base_angle + TAU * float(i) / FIRING_SAMPLES
			var spot: Vector2 = target.global_position + Vector2.from_angle(angle) * ring
			var d := global_position.distance_squared_to(spot)
			if d >= best_d or not map.layout.is_walkable(map.world_to_cell(spot)):
				continue
			if map.has_line_of_sight(spot, target.global_position, 0.0, Layers.WORLD):
				best = spot
				best_d = d
		if best != Vector2.INF:
			return best
	return best


func _begin_attack() -> void:
	if target == null:
		return
	_fired = 0
	if SERIES.has(style()):
		return
	match style():
		&"ricochet":
			_shoot(_shot_dir, _make_spec(), {"speed": 230.0, "range": definition.attack_range * 2.6, "bounces": 2, "style": "spark"})
		&"boomerang":
			for i in 3:
				var spec := _make_spec()
				spec.amount *= FAN_DAMAGE
				_shoot(_shot_dir.rotated(BOOMERANG_SPREAD * (i - 1)), spec, {"speed": 155.0, "range": 125.0, "returns": true, "style": "pan"})
		&"seeker":
			_shoot(_shot_dir, _make_spec(), {"speed": 78.0, "range": 330.0, "homing": 1.9, "radius": 5.0, "style": "wisp"})
		&"weave":
			for side: float in [-1.0, 1.0]:
				var spec := _make_spec()
				spec.amount *= 0.8
				_shoot(_shot_dir, spec, {"speed": 125.0, "weave": 26.0 * side, "style": "orb", "radius": 3.0})
		&"sinkhole":
			SkillZone.ground_layer(world).add_child(Sinkhole.new().setup(_wall_at, _make_spec(), definition.color))
		&"cluster":
			var glob := _lob_to(target.global_position, _make_spec(), GLOB_RADIUS * 0.9)
			glob.cluster = 3
			world.add_child(glob)
		&"firewall":
			var spec := _make_spec()
			spec.amount *= FIREWALL_DAMAGE
			spec.knockback *= 0.3
			SkillZone.ground_layer(world).add_child(SkillZone.new().setup(Faction.ENEMY, _wall_at, _wall_cells(), FIREWALL_RADIUS,
				FIREWALL_TIME, 0.5, spec, definition.color))
		&"fan":
			for i in 3:
				var spec := _make_spec()
				spec.amount *= FAN_DAMAGE
				_shoot(_shot_dir.rotated(FAN_SPREAD * (i - 1)), spec, {"speed": SHOT_SPEED[&"fan"]})
		&"bolt":
			_shoot(_shot_dir, _make_spec(), {"speed": SHOT_SPEED[&"bolt"]})
		&"burst":
			for i in BURST_SHOTS:
				var spec := _make_spec()
				spec.amount *= BURST_DAMAGE
				_shoot(_shot_dir.rotated(TAU * i / BURST_SHOTS), spec, {"speed": SHOT_SPEED[&"burst"]})
		_:
			var glob := _lob_to(target.global_position, _make_spec())
			if style() == &"puddle":
				var pool := _make_spec()
				pool.amount *= PUDDLE_DAMAGE
				if definition.pool_slow > 0.0:
					pool.status = {"slow": definition.pool_slow, "slow_time": PUDDLE_TICK + 0.4}
				glob.puddle_time = PUDDLE_TIME
				glob.puddle_tick = PUDDLE_TICK
				glob.puddle_spec = pool
			world.add_child(glob)


## Shoot and scoot (definition.skirmish): sideways to a new spot, not away.
func _recover_update(delta: float) -> Vector2:
	if definition.skirmish and _state_time <= 0.02:
		_skirmish_turn = 1.35 * _strafe_sign
	return super(delta)


func shot_range() -> float:
	return definition.attack_range + 40.0


## Straight shots mark their lane during the wind-up (a lane carries a direction: dodge sideways).
func danger_zone() -> Dictionary:
	match style():
		&"firewall":
			return {"position": _wall_at, "radius": FIREWALL_STEP * 2.0}
		&"sinkhole":
			return {"position": _wall_at, "radius": Sinkhole.RADIUS}
		&"toll":
			return {"position": global_position, "radius": definition.attack_range}
		&"fan", &"bolt", &"burst", &"ricochet", &"boomerang", &"seeker", &"weave", &"spiral", &"stitch":
			var half := shot_range() * 0.5
			return {"position": global_position + _shot_dir * half, "radius": half, "dir": _shot_dir}
	return {}


## Kicked back by its own shot.
func _body_offset() -> Vector2:
	if ai == AI.RECOVER and _state_time < RECOIL_TIME:
		return -_shot_dir * RECOIL * (1.0 - _state_time / RECOIL_TIME)
	return super()


const RECOIL := 4.0
const RECOIL_TIME := 0.16


## Series fire on; each shot is its own jolt.
func _show_attack(delta: float) -> void:
	if SERIES.has(style()):
		sprite.show_progress(_swing, fmod(_state_time / float(SERIES[style()][1]) * (0.25 if style() in [&"spiral", &"stitch"] else 1.0), 1.0))
		return
	super(delta)


func _draw() -> void:
	_draw_shadow(body_radius + 1.0)
	var inflate := telegraph_progress() * 3.0
	if sprite == null:
		var body := _body_color(definition.color)
		FastDraw.disc(self, Vector2(0, -6 - inflate * 0.5), 6.0 + inflate, body)
		FastDraw.disc(self, Vector2(0, -4), 4.0 + inflate * 0.5, body.lightened(0.25))
		FastDraw.disc(self, Vector2(facing.x * 2.5 - 1.5, -9 - inflate), 1.2, Color.YELLOW)
		FastDraw.disc(self, Vector2(facing.x * 2.5 + 1.5, -9 - inflate), 1.2, Color.YELLOW)
	if ai == AI.TELEGRAPH and Settings.show_telegraphs():
		if sprite == null:
			FastDraw.ring(self, Vector2(0, -6 - inflate * 0.5), 8.0 + inflate, Color(1, 0.3, 0.9, 0.8), 1.0)
		match style():
			&"boomerang":
				for i in 3:
					var d := _shot_dir.rotated(BOOMERANG_SPREAD * (i - 1))
					var tip := d * 125.0
					draw_line(d * 10.0, tip, Color(1.0, 0.3, 0.2, 0.25 + 0.4 * telegraph_progress()), 1.0)
					draw_arc(tip - d.orthogonal() * 4.0, 4.0, d.angle() - PI * 0.5, d.angle() + PI * 0.75, 8, Color(1.0, 0.6, 0.3, 0.8), 1.0)
			&"weave":
				for side: float in [-1.0, 1.0]:
					var pts := PackedVector2Array()
					for i in 25:
						var along := i / 24.0 * shot_range() * 0.8
						pts.append(_shot_dir * along + _shot_dir.orthogonal() * side * 26.0 * sin(along / 125.0 * SkillProjectile.WEAVE_RATE))
					draw_polyline(pts, Color(1.0, 0.3, 0.2, 0.2 + 0.45 * telegraph_progress()), 1.0)
			&"stitch":
				# The arc it will sweep, and which side it starts on.
				var k := telegraph_progress()
				var a0 := _shot_dir.angle() - STITCH_ARC * _strafe_sign
				var a1 := _shot_dir.angle() + STITCH_ARC * _strafe_sign
				draw_line(Vector2.from_angle(a0) * 10.0, Vector2.from_angle(a0) * shot_range() * 0.6, Color(1.0, 0.4, 0.3, 0.8), 1.0)
				draw_line(Vector2.from_angle(a1) * 10.0, Vector2.from_angle(a1) * shot_range() * 0.6, Color(1.0, 0.3, 0.2, 0.3), 1.0)
				draw_arc(Vector2.ZERO, 34.0, a0, lerpf(a0, a1, k), 12, Color(1.0, 0.5, 0.3, 0.8), 2.0)
			&"spiral":
				var k := telegraph_progress()
				for i in 5:
					var a := _shot_dir.angle() + i * TAU / 5.0 + k * 5.0
					draw_arc(Vector2.ZERO, 10.0 + 12.0 * k, a, a + 0.8, 5, Color(1.0, 0.4, 0.25, 0.3 + 0.5 * k), 1.0)
			&"toll":
				var k := telegraph_progress()
				FastDraw.ring(self, Vector2.ZERO, definition.attack_range, Color(1.0, 0.3, 0.2, 0.25 + 0.4 * k), 1.0)
				FastDraw.ring(self, Vector2.ZERO, 8.0 + 8.0 * k, Color(1.0, 0.5, 0.3, 0.8), 1.0)
			&"firewall":
				var k := telegraph_progress()
				for o in _wall_cells():
					var at := _wall_at + o - global_position
					FastDraw.disc(self, at, FIREWALL_RADIUS, Color(1.0, 0.3, 0.1, 0.1 + 0.3 * k))
					FastDraw.ring(self, at, FIREWALL_RADIUS * (0.4 + 0.6 * k), Color(1.0, 0.45, 0.2, 0.8), 1.0)
			&"sinkhole":
				var k := telegraph_progress()
				FastDraw.ring(self, _wall_at - global_position, Sinkhole.RADIUS, Color(1.0, 0.4, 0.25, 0.3 + 0.5 * k), 1.0)
				FastDraw.ring(self, _wall_at - global_position, Sinkhole.RADIUS * (1.0 - 0.7 * k), Color(1.0, 0.6, 0.3, 0.7), 1.0)
			&"seeker":
				var k := telegraph_progress()
				for i in 5:
					var a := _state_time * 6.0 + TAU * i / 5.0
					PixelBrush.dot(self, Vector2(0, -8) + Vector2.from_angle(a) * (16.0 - 12.0 * k), definition.color.lightened(0.4), 2)
			&"fan":
				for i in 3:
					var d := _shot_dir.rotated(FAN_SPREAD * (i - 1))
					draw_line(d * 10.0, d * shot_range() * 0.6, Color(1.0, 0.3, 0.2, 0.25 + 0.4 * telegraph_progress()), 1.0)
			&"burst":
				var k := telegraph_progress()
				for i in BURST_SHOTS:
					var d := _shot_dir.rotated(TAU * i / BURST_SHOTS)
					draw_line(d * 8.0, d * (8.0 + 30.0 * k), Color(1.0, 0.3, 0.2, 0.3 + 0.5 * k), 1.0)
			&"bolt", &"ricochet":
				var k := telegraph_progress()
				var side := _shot_dir.orthogonal() * 3.0
				var tip := _shot_dir * shot_range()
				draw_colored_polygon(PackedVector2Array([side, tip + side, tip - side, -side]), Color(1.0, 0.2, 0.15, 0.1 + 0.2 * k))
				draw_line(Vector2.ZERO, _shot_dir * shot_range() * k, Color(1.0, 0.4, 0.3, 0.8), 1.0)

