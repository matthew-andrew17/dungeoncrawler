class_name SkillProjectile
extends Node2D
## A straight shot (bolts, arrows, fireballs). Walls stop it; it pierces `pierce` enemies; an
## exploding shot (explode_radius) bursts on the first enemy or wall instead of hitting directly,
## and can leave burning ground (zone_dps for zone_time). The origin sits at foot level so walls
## and Y-sorting work; the hitbox and sprite ride at chest height.

const HEIGHT := 7.0
## Everything a mob has in the air, for HumanBrain to get out of the way of.
const ENEMY_SHOTS := &"enemy_shots"

var faction: int = Faction.PLAYER
var direction: Vector2 = Vector2.RIGHT
var speed: float = 300.0
var max_range: float = 200.0
var radius: float = 4.0
var pierce: int = 0
var spec: DamageSpec
var color: Color = Color.WHITE
var explode_radius: float = 0.0
var explosion_noise: float = 0.0
var zone_dps: float = 0.0
var zone_time: float = 0.0
## &"bolt", &"arrow", &"ball", &"missile" (Magic Missile), &"orb" (Arcane Orb), &"rock" (Stone Shard)
## &"wisp" (Grave Bolt), &"note" (Feedback Riff) &"page" (Citation), &"pan", &"spark" or &"shard" (mobs): look only.
var style: StringName = &"bolt"
## What a mob threw (ShotArt.KINDS), instead of a plain bolt.
var thing: StringName = &""
## Turn rate in radians a second toward the nearest enemy ahead (Magic Missile); 0 flies straight.
var homing: float = 0.0
const HOMING_RANGE := 150.0
## Only enemies within this angle of the flight line are chased, so a missile never U-turns.
const HOMING_CONE := 1.2
## Special-ammo look on top of the style: &"fire", &"glue", &"steel", &"confetti", &"pack" or none.
var trail: StringName = &""
## Recent chest-height positions (local to the world) for the trail.
## Walls it bounces off before one stops it (the Live-Wire Serpent's spark).
var bounces: int = 0
## Leaves each wall towards the nearest enemy it has a clear line to (Trick Shot).
var bank := false
const BANK_RANGE := 260.0
## Turns round at the end of its range, or at a wall, and flies back to whoever threw it (thrown pans).
var returns := false
var _returning := false
## Weaves from side to side of its line: how far (pixels; the sign is the side it starts on) and how fast.
var weave := 0.0
const WEAVE_RATE := 5.0
## Jumps on to this many more enemies after a hit, each for CHAIN_SHARE of the last (Grave Bolt, Footnote).
var chain := 0
const CHAIN_RANGE := 100.0
const CHAIN_SHARE := 0.7
## Breaks into this many splinters on the first thing it hits (Stone Shard).
var splinter := 0
const SPLINTER_SHARE := 0.35
## This many times wider by the end of its range (Chi Blast).
var grow := 1.0
var _born_radius := 4.0
var _history: PackedVector2Array = PackedVector2Array()
var _age: float = 0.0
var _travelled: float = 0.0
var _hits: int = 0
var _done: bool = false
var _hitbox: Hitbox
## Fire and blast shots trail real flame and smoke (FxParticles, in the world so it stays behind).
var _flames: FxParticles
var _smoke: FxParticles
var _fx_rng := RandomNumberGenerator.new()


func setup(p_faction: int, p_start: Vector2, p_direction: Vector2, p_spec: DamageSpec, params: Dictionary,
		p_color: Color) -> SkillProjectile:
	faction = p_faction
	position = p_start
	direction = p_direction.normalized() if p_direction.length() > 0.01 else Vector2.RIGHT
	spec = p_spec
	color = p_color
	speed = float(params.get("speed", speed))
	max_range = float(params.get("range", max_range))
	radius = float(params.get("radius", radius))
	pierce = int(params.get("pierce", 0))
	explode_radius = float(params.get("explode_radius", 0.0))
	explosion_noise = float(params.get("explosion_noise", 0.0))
	zone_dps = float(params.get("zone_dps", 0.0))
	zone_time = float(params.get("zone_time", 0.0))
	var look := StringName(str(params.get("style", "bolt")))
	thing = StringName(str(params.get("thing", ""))) if look == &"bolt" else &""
	style = &"ball" if explode_radius > 0.0 and look == &"bolt" else look
	homing = float(params.get("homing", 0.0))
	bounces = int(params.get("bounces", 0))
	bank = bool(params.get("bank", false))
	returns = bool(params.get("returns", false))
	weave = float(params.get("weave", 0.0))
	chain = int(params.get("chain", 0))
	splinter = int(params.get("splinter", 0))
	grow = float(params.get("grow", 1.0))
	_born_radius = radius
	trail = StringName(str(params.get("trail", "")))
	return self


func _ready() -> void:
	if faction == Faction.ENEMY:
		add_to_group(ENEMY_SHOTS)
	_hitbox = Hitbox.new()
	_hitbox.name = "Hitbox"
	add_child(_hitbox)
	_hitbox.setup(faction, radius)
	_hitbox.position = Vector2(0, -HEIGHT)
	# The shot itself stops at walls, so the hitbox doesn't need its own cover check.
	_hitbox.occluder_mask = 0
	if explode_radius <= 0.0:
		_hitbox.hit_landed.connect(_on_hit)
		_hitbox.activate(spec)
	if spec and Explosion.FIERY.has(spec.damage_type) and get_parent():
		_fx_rng.seed = hash(Vector2i(global_position)) ^ int(direction.angle() * 1000.0)
		_flames = FxParticles.make(get_parent(), true)
		_flames.auto_free = false
		_smoke = FxParticles.make(get_parent(), false, 1)
		_smoke.auto_free = false
		_flames.pixel = true
		_smoke.pixel = true
		# The shot glows: its core is drawn additively too.
		var mat := CanvasItemMaterial.new()
		mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		material = mat


## Flame licking back off the shot, rising as it cools to smoke, and the odd ember.
func _emit_flames(delta: float) -> void:
	var back := -direction
	var size := radius * (1.25 if style == &"ball" else 0.9)
	for i in (3 if style == &"ball" else 2):
		var jitter := Vector2(_fx_rng.randf_range(-1.0, 1.0), _fx_rng.randf_range(-1.0, 1.0)) * radius * 0.4
		_flames.emit(global_position + jitter - direction * speed * delta * float(i) / 3.0,
			back * speed * _fx_rng.randf_range(0.05, 0.2) + jitter * 3.0, _fx_rng.randf_range(0.16, 0.3), size, size * 0.35,
			FxParticles.FIRE, {"z": HEIGHT, "vz": _fx_rng.randf_range(4.0, 16.0), "gravity": -50.0, "drag": 2.0})
	if _fx_rng.randf() < 0.35:
		_smoke.emit(global_position, back * 20.0, _fx_rng.randf_range(0.4, 0.7), size * 0.5, size * 1.4, FxParticles.SMOKE,
			{"z": HEIGHT + 2.0, "vz": 14.0, "gravity": -10.0, "drag": 1.5, "delay": 0.08})
	if _fx_rng.randf() < 0.3:
		_flames.emit(global_position, back * 60.0 + direction.orthogonal() * _fx_rng.randf_range(-40.0, 40.0), 0.35, 1.8, 0.8,
			FxParticles.EMBER, {"z": HEIGHT, "vz": _fx_rng.randf_range(10.0, 50.0), "gravity": 200.0, "shape": FxParticles.Shape.STREAK})


func _physics_process(delta: float) -> void:
	if _done:
		return
	if explode_radius > 0.0 and _touching_enemy():
		_finish()
		return
	if homing > 0.0:
		_steer(delta)
	if _returning and _fly_home():
		return
	var step := direction * speed * delta
	if weave != 0.0:
		step += direction.orthogonal() * weave * WEAVE_RATE * cos(_age * WEAVE_RATE) * delta
	var hit := get_world_2d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters2D.create(global_position, global_position + step, Layers.WORLD))
	if not hit.is_empty():
		global_position = (hit.position as Vector2) - step.normalized() * 2.0
		if bounces > 0 and (hit.normal as Vector2).length_squared() > 0.5:
			bounces -= 1
			direction = direction.bounce(hit.normal)
			if bank:
				_bank_towards_someone()
			_hitbox.activate(spec)
			return
		if returns and not _returning:
			_turn_back()
			return
		_finish()
		return
	global_position += step
	_travelled += step.length()
	if _flames:
		_emit_flames(delta)
	if grow != 1.0:
		radius = _born_radius * lerpf(1.0, grow, clampf(_travelled / max_range, 0.0, 1.0))
		_hitbox.set_radius(radius)
	_age += delta
	if trail != &"" or style in [&"arrow", &"bolt", &"missile", &"wisp", &"orb", &"note"]:
		_history.append(global_position)
		if _history.size() > 7:
			_history.remove_at(0)
	if _travelled >= max_range:
		if returns and not _returning:
			_turn_back()
			return
		_finish()
		return
	queue_redraw()


func _bank_towards_someone() -> void:
	var best := BANK_RANGE
	for node in get_tree().get_nodes_in_group(&"enemies" if faction == Faction.PLAYER else &"players"):
		var next := node as Actor
		if next == null or not next.is_alive():
			continue
		var to := next.global_position - global_position
		if to.length() < best and to.length() > 1.0 and get_world_2d().direct_space_state.intersect_ray(
				PhysicsRayQueryParameters2D.create(global_position, next.global_position, Layers.WORLD)).is_empty():
			best = to.length()
			direction = to.normalized()


## Thrown pans: round it goes, and it can hit you again on the way home.
func _turn_back() -> void:
	_returning = true
	_travelled = 0.0
	max_range *= 1.6
	direction = -direction
	_hitbox.activate(spec)


## Steers for whoever threw it; true once it's home (or there's nobody to go home to).
func _fly_home() -> bool:
	var thrower := spec.source as Node2D if is_instance_valid(spec.source) else null
	if thrower == null or thrower.global_position.distance_to(global_position) < 9.0:
		_finish()
		return true
	direction = (thrower.global_position - global_position).normalized()
	return false


## Magic Missile: bend toward the nearest living target ahead, at most `homing` radians a second.
func _steer(delta: float) -> void:
	var best: Node2D = null
	var best_d := HOMING_RANGE
	var group := &"enemies" if faction == Faction.PLAYER else &"players"
	for node in get_tree().get_nodes_in_group(group):
		var target := node as Node2D
		if target == null or not target.has_method("is_alive") or not target.is_alive():
			continue
		var to := target.global_position - global_position
		var d := to.length()
		if d < best_d and absf(direction.angle_to(to)) <= HOMING_CONE:
			best = target
			best_d = d
	if best == null:
		return
	var want := direction.angle_to(best.global_position - global_position)
	direction = direction.rotated(clampf(want, -homing * delta, homing * delta)).normalized()


func _touching_enemy() -> bool:
	for area in _hitbox.get_overlapping_areas():
		var hurtbox := area as Hurtbox
		if hurtbox and hurtbox.faction != faction and hurtbox.health and hurtbox.health.is_alive():
			return true
	return false


func _on_hit(hurtbox: Hurtbox, _result: DamageResult) -> void:
	# Set dressing never eats a shot: it breaks and the shot goes on to whoever stood behind it.
	var prop := hurtbox.get_parent() as Breakable
	if prop and prop.kind == Breakable.DRESSING:
		return
	_hits += 1
	if faction == Faction.PLAYER:
		HitFx.make(get_parent(), &"fire" if _flames else AttackLook.SHOT_HITS.get(style, &"thump"), hurtbox.global_position, direction, color)
	if splinter > 0:
		_splinter(hurtbox)
	if chain > 0 and _jump_from(hurtbox):
		return
	if _hits > pierce:
		if returns and not _returning and faction == Faction.PLAYER:
			_turn_back()
			# Not straight back through whoever stopped it.
			_hitbox.skip(hurtbox.get_instance_id())
			return
		if not _returning or faction != Faction.PLAYER:
			_finish()


## Bends towards the nearest enemy it hasn't hit yet; false when nobody is in reach.
func _jump_from(hurtbox: Hurtbox) -> bool:
	var best: Node2D = null
	var best_d := CHAIN_RANGE
	for node in get_tree().get_nodes_in_group(&"enemies" if faction == Faction.PLAYER else &"players"):
		var next := node as Actor
		if next == null or not next.is_alive() or _hitbox.has_hit(next.hurtbox) or next.hurtbox == hurtbox:
			continue
		var d := next.global_position.distance_to(global_position)
		if d < best_d and get_world_2d().direct_space_state.intersect_ray(
				PhysicsRayQueryParameters2D.create(global_position, next.global_position, Layers.WORLD)).is_empty():
			best = next
			best_d = d
	if best == null:
		return false
	chain -= 1
	direction = (best.global_position - global_position).normalized()
	_travelled = 0.0
	max_range = CHAIN_RANGE * 1.3
	spec = spec.copy()
	spec.amount *= CHAIN_SHARE
	_hitbox.spec = spec
	return true


func _splinter(from: Hurtbox) -> void:
	var count := splinter
	splinter = 0
	for i in count:
		var dir := direction.rotated(lerpf(-0.7, 0.7, float(i) / maxi(1, count - 1)))
		var chip := SkillProjectile.new().setup(faction, global_position, dir, spec.share(SPLINTER_SHARE),
			{"speed": speed * 1.2, "range": 70.0, "radius": 3.0, "style": "shard"}, color)
		get_parent().add_child(chip)
		if from:
			chip._hitbox.skip(from.get_instance_id())


func _finish() -> void:
	if _done:
		return
	_done = true
	_hitbox.set_deferred("active", false)
	for fx: FxParticles in [_flames, _smoke]:
		if fx and is_instance_valid(fx):
			fx.auto_free = true
	var parent := get_parent()
	if explode_radius > 0.0:
		if splinter > 0:
			_splinter(null)
		parent.add_child(Explosion.new().setup(faction, global_position, explode_radius, spec, color, explosion_noise))
		if zone_dps > 0.0 and zone_time > 0.0:
			var burn := DamageSpec.new(zone_dps * SkillZone.DEFAULT_TICK, 0.0)
			burn.damage_type = spec.damage_type
			burn.source = spec.source if is_instance_valid(spec.source) else null
			SkillZone.ground_layer(parent).add_child(SkillZone.new().setup(faction, global_position, PackedVector2Array([Vector2.ZERO]),
				explode_radius * 0.8, zone_time, SkillZone.DEFAULT_TICK, burn, color))
	else:
		parent.add_child(Puff.new().setup(global_position + Vector2(0, -HEIGHT), color))
	queue_free()


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.5))
	FastDraw.disc(self, Vector2.ZERO, 2.0, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2.ZERO)
	var c := Vector2(0, -HEIGHT)
	_draw_trail(c)
	if thing != &"":
		ShotArt.draw(self, thing, c, direction, _age, radius, color)
		return
	match style:
		&"arrow":
			var tail := c - direction * 10.0
			if trail == &"" and not _history.is_empty():
				# A fading streak behind the shaft so the arrow can be followed.
				var from := _history[0] - global_position + c
				draw_line(from, tail, Color(1, 1, 0.9, 0.25), 1.0)
				draw_line(from.lerp(tail, 0.5), tail, Color(1, 1, 0.9, 0.4), 1.0)
			draw_line(tail, c, Color(0.85, 0.75, 0.55), 2.0)
			draw_colored_polygon(PackedVector2Array([c + direction * 2.0, c - direction * 2.0 + direction.orthogonal() * 2.0,
				c - direction * 2.0 - direction.orthogonal() * 2.0]), Color(0.92, 0.92, 0.97))
			draw_line(tail, tail - direction * 3.0 + direction.orthogonal() * 2.0, color, 1.0)
			draw_line(tail, tail - direction * 3.0 - direction.orthogonal() * 2.0, color, 1.0)
		&"ball":
			if _flames:
				# A churning white-hot core inside an orange halo (additive: it glows).
				var flick := 1.0 + 0.12 * sin(_age * 47.0) + 0.08 * sin(_age * 71.0)
				FastDraw.disc(self, c, radius * 1.7 * flick, Color(1.0, 0.35, 0.05, 0.22))
				# Pixel fireball (Flame Nova's palette): layered discs with a licking tail, and
				# a flame tongue streaming back off the top.
				PixelBrush.fireball(self, c, radius * 0.95 * flick, -direction, _age * 9.0)
				PixelBrush.flame(self, c - direction * radius * 1.2 + Vector2(0, radius * 0.4), radius * 1.4, radius * 2.2, _age * 14.0, 0.9)
				return
			FastDraw.disc(self, c - direction * 4.0, radius * 0.7, Color(color, 0.35))
			FastDraw.disc(self, c, radius, color)
			FastDraw.disc(self, c + Vector2(-1, -1), radius * 0.45, Color(1, 0.95, 0.7))
		&"missile":
			# A violet dart with a sparkling tail: thin streak, bright diamond head.
			var n := _history.size()
			for i in n:
				var t := float(i + 1) / float(n + 1)
				var p := _history[i] - global_position + c
				FastDraw.disc(self, p, 0.6 + 1.6 * t, Color(color, 0.12 + 0.45 * t))
				if i % 2 == 0:
					PixelBrush.dot(self, p + direction.orthogonal() * sin(_age * 30.0 + i) * 2.5, Color(1, 1, 1, 0.6 * t))
			var side := direction.orthogonal() * 2.2
			draw_colored_polygon(PackedVector2Array([c + direction * 5.0, c + side, c - direction * 3.0, c - side]), color)
			draw_colored_polygon(PackedVector2Array([c + direction * 3.0, c + side * 0.45, c - direction * 1.0, c - side * 0.45]),
				Color(1, 1, 1, 0.95))
		&"orb":
			# A humming sphere of force: soft halo, rotating motes, white core.
			var n := _history.size()
			for i in n:
				var t := float(i + 1) / float(n + 1)
				FastDraw.disc(self, _history[i] - global_position + c, radius * 0.6 * t, Color(color, 0.1 + 0.25 * t))
			var pulse := 1.0 + 0.1 * sin(_age * 25.0)
			FastDraw.disc(self, c, radius * 1.6 * pulse, Color(color, 0.2))
			FastDraw.disc(self, c, radius * pulse, color)
			FastDraw.disc(self, c, radius * 0.5, Color(1, 1, 1, 0.9))
			for i in 3:
				var a := _age * 9.0 + TAU * i / 3.0
				PixelBrush.dot(self, c + Vector2(cos(a), sin(a) * 0.5) * radius * 1.5, Color(1, 1, 1, 0.85), 1)
		&"knife":
			# A thrown blade turning end over end: steel, a wrapped grip, a thin line of where it has been.
			if not _history.is_empty():
				draw_line(_history[0] - global_position + c, c, Color(0.85, 0.92, 1.0, 0.22), 1.0)
			var along := Vector2.from_angle(direction.angle() + _age * 22.0)
			var flat := along.orthogonal() * 1.4
			draw_line(c - along * 5.0, c - along * 1.0, Color(0.32, 0.22, 0.16), 2.0)
			draw_colored_polygon(PackedVector2Array([c - along + flat, c + along * 3.0 + flat, c + along * 6.5, c + along * 3.0 - flat, c - along - flat]),
				Color(0.72, 0.78, 0.86))
			draw_line(c - along + flat, c + along * 5.5, Color(0.96, 0.98, 1.0), 1.0)
		&"coin":
			# A coin on edge, turning.
			var turn := absf(cos(_age * 20.0))
			PixelBrush.disc(self, c, 1.0 + 3.0 * turn, 4.0, Color(0.5, 0.32, 0.05))
			PixelBrush.disc(self, c, maxf(0.5, 3.0 * turn), 3.0, color)
			PixelBrush.dot(self, c + Vector2(-1, -2), Color(1, 1, 0.85), 1)
			PixelBrush.line(self, c - direction * 5.0, c - direction * 12.0, Color(color, 0.35), 1)
		&"needle":
			PixelBrush.line(self, c - direction * 15.0, c - direction * 5.0, Color(color, 0.3), 1)
			PixelBrush.line(self, c - direction * 5.0, c + direction * 4.0, Color(0.95, 0.98, 1.0), 1)
			PixelBrush.dot(self, c - direction * 5.0, color, 2)
		&"panda":
			_draw_runner()
		&"rock":
			# A tumbling chunk of stone with grit falling off it.
			var spin := _age * 14.0
			var pts := PackedVector2Array()
			for i in 6:
				var a := spin + TAU * i / 6.0
				var r := radius * (0.85 + 0.3 * float((i * 7) % 3) / 2.0)
				pts.append(c + Vector2(cos(a), sin(a)) * r)
			draw_colored_polygon(pts, color.darkened(0.25))
			draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0.25, 0.2, 0.15), 1.0)
			FastDraw.disc(self, c + Vector2(-1.5, -1.5), radius * 0.35, color.lightened(0.3))
			for i in 3:
				var fall := fmod(_age * 3.0 + i * 0.33, 1.0)
				PixelBrush.dot(self, c - direction * (4.0 + 6.0 * fall) + Vector2(i - 1, fall * 6.0), Color(0.55, 0.47, 0.35, 1.0 - fall))
		&"note":
			# A thrown screech: a quaver riding three shaking sound arcs.
			var a := direction.angle()
			for i in 3:
				var rr := (3.0 + i * 3.0) * radius / 6.0 + sin(_age * 40.0) * 0.8
				draw_arc(c - direction * (i * 3.0), rr, a - 0.8, a + 0.8, 6, Color(color, 0.8 - 0.22 * i), 1.0)
			var head := c + Vector2(0, 2)
			FastDraw.disc(self, head, 2.2, Color(1, 1, 1))
			draw_line(head + Vector2(2, 0), head + Vector2(2, -7), Color(1, 1, 1), 1.0)
			draw_line(head + Vector2(2, -7), head + Vector2(5, -5), Color(1, 1, 1), 1.0)
		&"page":
			# A tumbling sheet of paper with lines of small print on it.
			var spin := sin(_age * 16.0)
			var w := Vector2(4.0 * spin, 0.0)
			var h := Vector2(0.0, -5.0)
			var o := c - w * 0.5 - h * 0.5
			draw_colored_polygon(PackedVector2Array([o, o + w, o + w + h, o + h]), Color(0.97, 0.94, 0.85))
			for i in 3:
				var y := h * (0.25 + 0.25 * i)
				draw_line(o + y + w * 0.15, o + y + w * 0.85, Color(0.3, 0.3, 0.4, 0.8), 1.0)
		&"pan":
			# A copper saucepan, spinning flat: rim, dark inside, handle.
			var a := _age * 15.0
			PixelBrush.line(self, c, c + Vector2(cos(a), sin(a) * 0.6) * radius * 2.6, Color(0.24, 0.17, 0.14), 2)
			PixelBrush.blob(self, c, radius, color)
			PixelBrush.disc(self, c.floor(), radius * 0.55, radius * 0.4, color.darkened(0.55))
		&"spark":
			# A live spark: a jagged bright line that never sits still.
			var back := c - direction * 13.0
			var last := back
			for i in 4:
				var p := back.lerp(c, (i + 1) / 4.0)
				if i < 3:
					p += direction.orthogonal() * sin(_age * 70.0 + i * 2.4) * 3.0
				PixelBrush.line(self, last, p, Color(color.lightened(0.2), 0.5 + 0.15 * i), 2)
				PixelBrush.line(self, last, p, Color(1, 1, 0.95, 0.9), 1)
				last = p
		&"shard":
			# A splinter (bone, a nail, a screw), end over end.
			var along := direction.rotated(sin(_age * 20.0) * 0.5) * radius
			PixelBrush.line(self, c - along, c + along, color.darkened(0.6), 3)
			PixelBrush.line(self, c - along, c + along, color.lightened(0.25), 1)
		&"wisp":
			# A cold green wisp: a wavering head and a ghostly tail that curls behind it.
			var n := _history.size()
			for i in n:
				var t := float(i + 1) / float(n + 1)
				var wave := direction.orthogonal() * sin(_age * 18.0 - i * 0.9) * 2.5 * (1.0 - t)
				FastDraw.disc(self, _history[i] - global_position + c + wave, radius * (0.3 + 0.5 * t), Color(color, 0.1 + 0.35 * t))
			FastDraw.disc(self, c, radius * 1.2, Color(color, 0.3))
			FastDraw.disc(self, c, radius * 0.75, color)
			FastDraw.disc(self, c + direction * 1.0, radius * 0.3, Color(0.9, 1, 0.9))
		_:
			if _flames:
				var flick := 1.0 + 0.15 * sin(_age * 53.0)
				FastDraw.disc(self, c, radius * 1.3 * flick, Color(1.0, 0.4, 0.08, 0.3))
				# A small pixel flame comet: bright head, a tongue streaming behind.
				PixelBrush.fireball(self, c, radius * 0.8 * flick, -direction, _age * 11.0)
				PixelBrush.flame(self, c - direction * radius * 1.5 + Vector2(0, radius * 0.3), radius * 1.6, radius * 2.4, _age * 16.0, 0.85)
				return
			if trail == &"":
				# Sparks left behind along the bolt's path.
				var n := _history.size()
				for i in n:
					var t := float(i + 1) / float(n + 1)
					FastDraw.disc(self, _history[i] - global_position + c, radius * 0.25 + radius * 0.35 * t, Color(color, 0.15 + 0.4 * t))
			draw_line(c - direction * 7.0, c, Color(color, 0.5), radius * 0.8)
			FastDraw.disc(self, c, radius * 0.7, color)
			FastDraw.disc(self, c, radius * 0.35, Color(1, 1, 0.85))

## One of the pack at a dead run (Stampede): body stretched out, tail streaming, dust behind.
func _draw_runner() -> void:
	var stride := sin(_age * 26.0 + position.y)
	var flip := -1.0 if direction.x < 0.0 else 1.0
	for i in 3:
		var back := -direction * (9.0 + 6.0 * i) + Vector2(0, -1.0 - i)
		PixelBrush.disc(self, back, 3.5 - 0.6 * i, 2.5 - 0.5 * i, Color(0.75, 0.7, 0.6, 0.35 - 0.1 * i))
	draw_set_transform(Vector2(0, -absf(stride) * 3.0), 0.0, Vector2(flip, 1.0) * 1.25)
	var dark := Color(0.16, 0.16, 0.19)
	for x: float in [-4.0, 3.0]:
		draw_line(Vector2(x, -3), Vector2(x + stride * 3.0, 0), dark, 1.5)
	for i in 4:
		FastDraw.disc(self, Vector2(-7 - i * 2, -5 - stride * 0.5 * i), 1.8, dark if i % 2 == 0 else color)
	draw_rect(Rect2(-6, -8, 11, 5), color)
	draw_rect(Rect2(-6, -8, 11, 1), color.lightened(0.25))
	FastDraw.disc(self, Vector2(7, -8), 3.2, color)
	draw_rect(Rect2(5, -9, 5, 2), dark)
	draw_rect(Rect2(8, -9, 1, 1), Color(1, 1, 0.8))
	draw_rect(Rect2(5, -12, 2, 2), dark)
	draw_set_transform(Vector2.ZERO)


## Special-ammo flair, drawn behind the shot: flames and embers, glue drips, a steel glint, confetti.
func _draw_trail(c: Vector2) -> void:
	if trail == &"":
		return
	var n := _history.size()
	for i in n:
		var p := _history[i] - global_position + c
		var t := float(i + 1) / float(n + 1)
		var wobble := direction.orthogonal() * sin(_age * 40.0 + i * 1.7) * 1.2
		match trail:
			&"fire":
				FastDraw.disc(self, p + wobble, 0.6 + t * 1.8, Color(1.0, 0.35 + 0.4 * t, 0.1, 0.25 + 0.5 * t))
			&"glue":
				FastDraw.disc(self, p + Vector2(0, (1.0 - t) * 3.0), 0.5 + t, Color(0.75, 0.95, 0.4, 0.2 + 0.5 * t))
			&"pack":
				# Two things running alongside it.
				for s: float in [-1.0, 1.0]:
					PixelBrush.dot(self, p + direction.orthogonal() * s * (2.0 + 5.0 * (1.0 - t)), Color(1.0, 0.7, 0.3, 0.2 + 0.7 * t), 2)
			&"steel":
				if i > 0:
					draw_line(_history[i - 1] - global_position + c, p, Color(0.85, 0.9, 1.0, 0.15 + 0.5 * t), 1.0)
			&"confetti":
				var hue := fmod(float(i) * 0.17 + _age * 2.0, 1.0)
				draw_rect(Rect2(p + wobble * 2.0, Vector2(1.5, 1.5)), Color.from_hsv(hue, 0.8, 1.0, 0.4 + 0.5 * t))
	match trail:
		&"fire":
			var flicker := 1.0 + 0.3 * sin(_age * 55.0)
			FastDraw.disc(self, c, 2.6 * flicker, Color(1.0, 0.45, 0.1, 0.55))
			FastDraw.disc(self, c, 1.4 * flicker, Color(1.0, 0.9, 0.45, 0.9))
		&"glue":
			FastDraw.disc(self, c, 1.8, Color(0.75, 0.95, 0.4, 0.8))
		&"steel":
			FastDraw.disc(self, c, 1.2, Color(1, 1, 1, 0.6 + 0.4 * sin(_age * 30.0)))
