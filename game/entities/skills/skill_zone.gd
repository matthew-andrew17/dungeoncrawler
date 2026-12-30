class_name SkillZone
extends Node2D
## Lingering damage on the ground (Fire Wall, burning ground): one hitbox made of one or more circles
## that bites everything inside every `tick` seconds until `duration` runs out.
##
## Fire and blast zones (Explosion.FIERY: burning ground, Fire Wall) burn like the fireball that made
## them: a charred patch with a glowing ember bed on the floor, and real flame tongues, embers and
## smoke (FxParticles, the fireball's own colour ramps) that flare up, lick upwards and die down as it
## runs out. Other zones (acid, sludge: puddle spitters) are a pool of liquid: it splats out from the impact
## with a ragged, slowly wobbling edge and stray droplets, glints, bubbles that swell and pop, and shrinks
## back to a damp stain as it dries.

const DEFAULT_TICK := 0.5

var faction: int = Faction.PLAYER
var offsets: PackedVector2Array = PackedVector2Array([Vector2.ZERO])
var radius: float = 16.0
var duration: float = 3.0
var tick: float = DEFAULT_TICK
var spec: DamageSpec
var color: Color = Color(1, 0.4, 0.05)
## Slippery, not harmful: whoever stands in it gets the spec's status and no damage (a wet floor, wet cement).
var status_only := false
## How it's drawn: a pool or a fire by default, else &"spikes" (Caltrops), &"mosh" (Mosh Pit), &"dark" (Blackout),
## &"void" (Singularity) or &"radio" (Pirate Radio).
var look: StringName = &""
## Whatever it bites loses track of everyone for this long (Blackout).
var blind_time := 0.0
## Bites but isn't drawn: the other half of a pool that hurts both sides (BarrelBurst).
var unseen := false
var _t: float = 0.0
var _tick_t: float = 0.0
var _hitbox: Hitbox
## Fiery zones only: flames (additive, over actors), smoke, the glowing ember bed (an additive child on
## the floor layer) and a cosmetic RNG (seeded from the position, never a gameplay stream).
var fiery := false
var _flames: FxParticles
## Pixel flame tongues standing in the patch (drawn in the y-sorted World), and their seeds.
var _tongues: Node2D
var _tongue_list: Array = []
var _smoke: FxParticles
var _glow: Node2D
var _fx_rng := RandomNumberGenerator.new()
var _emit_debt := 0.0
## Ember specks in the bed: [offset index, position, phase, size], fixed when the zone starts.
var _specks: Array = []
## Liquid pools: stray droplets [offset index, position, size]; live bubbles [offset index, position, age, life, size].
var _drops: Array = []
var _bubbles: Array = []
var _bubble_debt := 0.0


## Ground effects live on the FloorDecals layer (above the floor, under bodies) when there is one.
static func ground_layer(world: Node) -> Node:
	var decals := world.get_parent().get_node_or_null("FloorDecals") if world and world.get_parent() else null
	return decals if decals else world


func setup(p_faction: int, p_center: Vector2, p_offsets: PackedVector2Array, p_radius: float, p_duration: float,
		p_tick: float, p_spec: DamageSpec, p_color: Color) -> SkillZone:
	faction = p_faction
	position = p_center
	offsets = p_offsets if not p_offsets.is_empty() else PackedVector2Array([Vector2.ZERO])
	radius = p_radius
	duration = p_duration
	tick = maxf(0.1, p_tick)
	spec = p_spec
	color = p_color
	return self


func _ready() -> void:
	# Enemy pools are hazards: bots step out of them like any other telegraphed threat.
	if faction == Faction.ENEMY:
		add_to_group("hazards")
	_hitbox = Hitbox.new()
	_hitbox.name = "Hitbox"
	add_child(_hitbox)
	_hitbox.setup(faction, radius)
	_hitbox.position = Vector2(0, -4)
	if blind_time > 0.0:
		_hitbox.hit_landed.connect(_on_bite)
	# One Area2D with a circle per offset: a target inside two circles is still bitten once per tick.
	(_hitbox.get_child(0) as CollisionShape2D).position = offsets[0]
	for i in range(1, offsets.size()):
		var shape := CollisionShape2D.new()
		var circle := CircleShape2D.new()
		circle.radius = radius
		shape.shape = circle
		shape.position = offsets[i]
		_hitbox.add_child(shape)
	# Enemy pools give a beat to step out before the first bite (it lands on top of an impact).
	if faction != Faction.ENEMY:
		_hitbox.activate(spec)
	if unseen:
		visible = false
		return
	fiery = spec != null and Explosion.FIERY.has(spec.damage_type)
	if fiery:
		_start_fire()
	else:
		_start_pool()


## The fire layers: flames and smoke go in the y-sorted World (above bodies, like the fireball's own
## trail); the ember bed glows additively on the floor just above the charred patch.
func _start_fire() -> void:
	_fx_rng.seed = hash(Vector2i(global_position)) ^ int(duration * 1000.0)
	var layer: Node = get_parent()
	if layer and layer.name == &"FloorDecals" and layer.get_parent():
		layer = layer.get_parent().get_node_or_null("World")
	if layer == null:
		layer = get_parent()
	_flames = FxParticles.make(layer, true)
	_flames.auto_free = false
	_smoke = FxParticles.make(layer, false, 1)
	_smoke.auto_free = false
	# Pixel flames, like Flame Nova's, so the burning ground sits with the painted sprites.
	_flames.pixel = true
	_smoke.pixel = true
	_tongues = Node2D.new()
	_tongues.draw.connect(_draw_tongues)
	_tongues.global_position = global_position
	layer.add_child(_tongues)
	for i in offsets.size():
		for k in clampi(int(radius * 0.35), 3, 12):
			var a := _fx_rng.randf() * TAU
			var d := sqrt(_fx_rng.randf()) * radius * 0.8
			_tongue_list.append([i, Vector2.from_angle(a) * d * Vector2(1.0, SQUASH), _fx_rng.randf() * TAU,
				_fx_rng.randf_range(0.7, 1.3), _fx_rng.randf_range(3.5, 5.5)])
	_glow = Node2D.new()
	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = mat
	_glow.draw.connect(_draw_glow)
	add_child(_glow)
	for i in offsets.size():
		for k in clampi(int(radius * 0.9), 6, 30):
			var a := _fx_rng.randf() * TAU
			var d := sqrt(_fx_rng.randf()) * radius * 0.85
			_specks.append([i, Vector2.from_angle(a) * d * Vector2(1.0, SQUASH), _fx_rng.randf() * TAU, _fx_rng.randf_range(0.6, 1.6)])
	# The flare-up as it catches.
	for o in offsets:
		for k in clampi(int(radius * 0.6), 4, 14):
			_emit_flame(o, 1.6)


func _exit_tree() -> void:
	if _tongues and is_instance_valid(_tongues):
		_tongues.queue_free()
	for fx: FxParticles in [_flames, _smoke]:
		if fx and is_instance_valid(fx):
			fx.auto_free = true
			fx.set_process(true)


## How strongly it burns now: a quick flare at the start, steady, then dying down over the last second.
func _heat() -> float:
	var flare := 1.0 + 0.6 * clampf(1.0 - _t / 0.3, 0.0, 1.0)
	return flare * clampf((duration - _t) / 1.0, 0.0, 1.0)


## One tongue of flame somewhere in the patch at offset `o`: it rises, shrinks and cools to smoke red.
func _emit_flame(o: Vector2, boost: float = 1.0) -> void:
	var a := _fx_rng.randf() * TAU
	var d := sqrt(_fx_rng.randf()) * radius * 0.88
	var at := global_position + o + Vector2.from_angle(a) * d * Vector2(1.0, SQUASH)
	var size := clampf(radius * 0.17, 2.5, 4.5) * _fx_rng.randf_range(0.7, 1.25) * boost
	_flames.emit(at, Vector2(_fx_rng.randf_range(-6.0, 6.0), _fx_rng.randf_range(-3.0, 3.0)), _fx_rng.randf_range(0.3, 0.55),
		size, size * 0.2, FxParticles.FIRE, {"z": _fx_rng.randf_range(0.0, 2.0), "vz": _fx_rng.randf_range(18.0, 36.0) * boost,
		"gravity": -40.0, "drag": 1.5})


func _process_fire(delta: float) -> void:
	var heat := _heat()
	if heat <= 0.0:
		return
	# Flames per second for each circle, by its area; embers and smoke now and then.
	# A line of fire burns thinner per circle: each wall was keeping over a hundred flames alive.
	_emit_debt += delta * clampf(radius * 2.4, 16.0, 60.0) * heat * (1.0 + LINE_FLAMES * (offsets.size() - 1))
	while _emit_debt >= 1.0:
		_emit_debt -= 1.0
		var o := offsets[_fx_rng.randi() % offsets.size()]
		_emit_flame(o)
		if _fx_rng.randf() < 0.12:
			var at := global_position + o + Vector2(_fx_rng.randf_range(-1.0, 1.0), _fx_rng.randf_range(-1.0, 1.0) * SQUASH) * radius * 0.6
			_flames.emit(at, Vector2(_fx_rng.randf_range(-30.0, 30.0), _fx_rng.randf_range(-15.0, 15.0)), _fx_rng.randf_range(0.4, 0.8),
				1.8, 0.8, FxParticles.EMBER, {"z": 2.0, "vz": _fx_rng.randf_range(40.0, 90.0), "gravity": 140.0,
				"shape": FxParticles.Shape.STREAK})
		if _fx_rng.randf() < 0.1:
			var at := global_position + o + Vector2(_fx_rng.randf_range(-1.0, 1.0), _fx_rng.randf_range(-1.0, 1.0) * SQUASH) * radius * 0.5
			var s := clampf(radius * 0.3, 3.0, 7.0)
			_smoke.emit(at, Vector2(_fx_rng.randf_range(-5.0, 5.0), 0.0), _fx_rng.randf_range(0.8, 1.3), s * 0.6, s * 1.6,
				FxParticles.SMOKE, {"z": 8.0, "vz": _fx_rng.randf_range(10.0, 18.0), "gravity": -6.0, "drag": 1.0})


func _physics_process(delta: float) -> void:
	_t += delta
	_tick_t += delta
	if _t >= duration:
		queue_free()
		return
	if _tick_t >= tick:
		_tick_t -= tick
		if status_only:
			_apply_status()
		else:
			_hitbox.activate(spec)
	if unseen:
		return
	if fiery:
		_process_fire(delta)
		# Flames flicker at 30 a second, and the char under them only changes as it fades.
		if (Engine.get_physics_frames() + _phase) % FIRE_REDRAW_EVERY == 0:
			_glow.queue_redraw()
			_tongues.queue_redraw()
		if _t < duration - SCORCH_FADE:
			return
	else:
		_process_pool(delta)
		# A settled pool only wobbles and bubbles: 20 redraws a second is plenty, and a crowd of puddle
		# spitters keeps dozens of them alive at once.
		if _t > SPLAT_TIME and (Engine.get_physics_frames() + _phase) % POOL_REDRAW_EVERY != 0:
			return
	queue_redraw()


func is_telegraphing() -> bool:
	return faction == Faction.ENEMY


func telegraph_progress() -> float:
	return 1.0


func danger_zone() -> Dictionary:
	# Lingering: already active, so step out of it (a roll would be wasted on it).
	var near := offsets[0]
	if offsets.size() > 1:
		# A line of fire: the part that matters is the one next to whoever is nearest.
		var pc := PlayerRegistry.get_nearest(global_position)
		for o in offsets:
			if pc and pc.global_position.distance_squared_to(global_position + o) < pc.global_position.distance_squared_to(global_position + near):
				near = o
		# Straight off the line, not along it into the next flame.
		return {"position": global_position + near, "radius": radius, "lingering": true, "dir": (offsets[1] - offsets[0]).normalized()}
	return {"position": global_position + near, "radius": radius, "lingering": true}


func _apply_status() -> void:
	for area in _hitbox.get_overlapping_areas():
		var hurtbox := area as Hurtbox
		if hurtbox and hurtbox.faction != faction and hurtbox.get_parent().has_method("apply_status"):
			hurtbox.get_parent().apply_status(spec.status, spec.source if is_instance_valid(spec.source) else null)


func _on_bite(target: Hurtbox, _result: DamageResult) -> void:
	var foe := target.get_parent() as EnemyBase
	if foe:
		foe.lose_track(blind_time)


## Ground ellipses are squashed to the isometric floor.
const SQUASH := 0.6


func _draw() -> void:
	if fiery:
		_draw_scorch()
		return
	if look != &"":
		_draw_look()
		return
	_draw_pool()


## The patches that aren't a liquid: a scatter of spikes, a pit of elbows, a hole in the light.
func _draw_look() -> void:
	var fade := clampf(_t / 0.15, 0.0, 1.0) * clampf((duration - _t) / 0.6, 0.0, 1.0)
	var squash := Vector2(1.0, SQUASH)
	for o in offsets:
		match look:
			&"spikes":
				draw_set_transform(o, 0.0, squash)
				FastDraw.ring(self, Vector2.ZERO, radius, Color(color, 0.3 * fade), 1.0)
				draw_set_transform(Vector2.ZERO)
				var count := clampi(int(radius * 0.7), 10, 30)
				for k in count:
					# Sunflower spacing: even, but not a grid.
					var at := o + Vector2.from_angle(k * 2.4) * radius * 0.93 * sqrt((k + 0.5) / count) * squash
					draw_line(at + Vector2(-2.5, 1), at + Vector2(2.5, 1), Color(0.12, 0.13, 0.15, 0.7 * fade), 1.0)
					draw_line(at + Vector2(-2, 0.5), at + Vector2(1, -1.5), Color(0.6, 0.65, 0.7, fade), 1.0)
					draw_line(at + Vector2(2, 0.5), at + Vector2(-0.5, -3.5), Color(0.88, 0.92, 0.95, fade), 1.0)
			&"mosh":
				draw_set_transform(o, 0.0, squash)
				FastDraw.disc(self, Vector2.ZERO, radius, Color(color, 0.14 * fade))
				FastDraw.ring(self, Vector2.ZERO, radius, Color(color, 0.8 * fade), 1.5)
				# Rings closing in on the middle, and streaks going round with the crowd.
				for k in 3:
					var in_t := fmod(_t * 0.9 + k / 3.0, 1.0)
					FastDraw.ring(self, Vector2.ZERO, radius * (1.0 - in_t), Color(color.lightened(0.3), 0.6 * in_t * fade), 1.5)
				for k in 10:
					var a := _t * 5.0 + TAU * k / 10.0
					var r := radius * (0.45 + 0.4 * float((k * 7) % 5) / 4.0)
					draw_line(Vector2.from_angle(a) * r, Vector2.from_angle(a - 0.35) * r, Color(1, 1, 1, 0.5 * fade), 1.5)
				draw_set_transform(Vector2.ZERO)
			&"void":
				draw_set_transform(o, 0.0, squash)
				# A hole with everything near it on the way in, tighter as it runs out of time.
				var pinch := lerpf(1.0, 0.55, clampf(_t / duration, 0.0, 1.0))
				FastDraw.disc(self, Vector2.ZERO, radius, Color(color.darkened(0.6), 0.3 * fade))
				for k in 16:
					var in_t := fmod(_t * 1.3 + k * 0.137, 1.0)
					var a := k * 2.4 + in_t * 3.5
					var r := radius * (1.0 - in_t)
					draw_line(Vector2.from_angle(a) * r, Vector2.from_angle(a - 0.3) * (r + 7.0), Color(color.lightened(0.3), in_t * fade), 1.5)
				FastDraw.ring(self, Vector2.ZERO, radius * 0.36 * pinch + sin(_t * 30.0), Color(1, 1, 1, 0.9 * fade), 1.5)
				FastDraw.disc(self, Vector2.ZERO, radius * 0.33 * pinch, Color(0.02, 0.0, 0.05, fade))
				draw_set_transform(Vector2.ZERO)
			&"radio":
				draw_set_transform(o, 0.0, squash)
				FastDraw.ring(self, Vector2.ZERO, radius, Color(color, 0.35 * fade), 1.0)
				# One ring a broadcast, out to where it is felt.
				var beat := clampf(_tick_t / tick, 0.0, 1.0)
				for k in 3:
					FastDraw.ring(self, Vector2.ZERO, radius * clampf(beat * 1.6 - 0.18 * k, 0.0, 1.0), Color(color.lightened(0.2), (1.0 - beat) * fade), 2.0)
				draw_set_transform(Vector2.ZERO)
				# A speaker with an aerial taped to it.
				var thump := 1.0 if beat < 0.15 else 0.0
				draw_rect(Rect2(o + Vector2(-7, -19), Vector2(14, 20)), Color(0.07, 0.06, 0.08, fade))
				draw_rect(Rect2(o + Vector2(-6, -18), Vector2(12, 18)), Color(0.24, 0.21, 0.26, fade))
				PixelBrush.disc(self, o + Vector2(0, -6), 4.0 + thump, 4.0 + thump, Color(0.08, 0.07, 0.09, fade))
				PixelBrush.disc(self, o + Vector2(0, -6), 2.0 + thump, 2.0 + thump, Color(color, fade))
				PixelBrush.disc(self, o + Vector2(0, -14), 2.0, 2.0, Color(0.08, 0.07, 0.09, fade))
				PixelBrush.line(self, o + Vector2(4, -19), o + Vector2(9, -34), Color(0.75, 0.75, 0.8, fade), 1)
				PixelBrush.dot(self, o + Vector2(9, -35), Color(1.0, 0.25, 0.2, fade if thump > 0.0 else 0.5 * fade), 2)
			&"dark":
				draw_set_transform(o, 0.0, squash)
				for k in 4:
					FastDraw.disc(self, Vector2.ZERO, radius * (1.0 - 0.13 * k), Color(0.02, 0.0, 0.06, 0.38 * fade))
				# The lights try to come back on at the edge.
				var flicker := 0.35 + 0.35 * absf(sin(_t * 17.0) * sin(_t * 5.3))
				FastDraw.ring(self, Vector2.ZERO, radius, Color(color.lightened(0.2), flicker * fade), 1.0)
				draw_set_transform(Vector2.ZERO)


## The charred patch under the fire: a ragged dark ellipse that stays a moment after the flames.
func _draw_scorch() -> void:
	var fade := clampf((duration - _t) / SCORCH_FADE, 0.0, 1.0)
	for o in offsets:
		draw_set_transform(o, 0.0, Vector2(1.0, SQUASH))
		var ragged := PackedVector2Array()
		for k in 18:
			var a := TAU * float(k) / 18.0
			ragged.append(Vector2.from_angle(a) * radius * (0.92 + 0.1 * sin(a * 5.0 + o.x)))
		draw_colored_polygon(ragged, Color(0.07, 0.04, 0.03, 0.45 * fade))
		FastDraw.disc(self, Vector2.ZERO, radius * 0.7, Color(0.05, 0.03, 0.02, 0.35 * fade))
		draw_set_transform(Vector2.ZERO)


## Flame tongues standing in the fire: they flare as it catches, sway, and sink as it dies down.
func _draw_tongues() -> void:
	var heat := minf(1.0, _heat())
	var fade := clampf((duration - _t) / 0.8, 0.0, 1.0)
	var tall := (7.0 + radius * 0.2) * clampf(heat, 0.0, 1.2) * (0.5 + 0.5 * fade)
	for tg: Array in _tongue_list:
		var o: Vector2 = offsets[int(tg[0])]
		var flick := 0.8 + 0.2 * sin(_t * 11.0 + float(tg[2]))
		PixelBrush.flame(_tongues, o + (tg[1] as Vector2), float(tg[4]), tall * float(tg[3]) * flick,
			float(tg[2]) + _t * 13.0, fade)


## The ember bed (additive): a soft orange heat glow that breathes, and specks of coal flickering
## white-hot to deep red.
func _draw_glow() -> void:
	var heat := minf(1.0, _heat())
	var fade := clampf((duration - _t) / 0.6, 0.0, 1.0)
	var breathe := 0.85 + 0.15 * sin(_t * 9.0) + 0.06 * sin(_t * 23.0)
	for o in offsets:
		_glow.draw_set_transform(o, 0.0, Vector2(1.0, SQUASH))
		FastDraw.disc(_glow, Vector2.ZERO, radius * 1.05, Color(0.55, 0.14, 0.02, 0.22 * fade * breathe))
		FastDraw.disc(_glow, Vector2.ZERO, radius * 0.75, Color(0.9, 0.32, 0.05, 0.22 * fade * breathe))
		FastDraw.disc(_glow, Vector2.ZERO, radius * 0.4, Color(1.0, 0.6, 0.2, 0.2 * heat * breathe))
		# A faint hot rim, so the edge of what burns stays readable.
		FastDraw.ring(_glow, Vector2.ZERO, radius * 0.97, Color(1.0, 0.42, 0.1, 0.3 * fade * breathe), 1.0)
		_glow.draw_set_transform(Vector2.ZERO)
	for sp: Array in _specks:
		var o: Vector2 = offsets[int(sp[0])]
		var flick := 0.5 + 0.5 * sin(_t * 7.0 + float(sp[2]))
		var c := FxParticles.sample(FxParticles.EMBER, 1.0 - flick * heat)
		_glow.draw_rect(Rect2(o + (sp[1] as Vector2) - Vector2.ONE * 0.5 * float(sp[3]), Vector2.ONE * float(sp[3])),
			Color(c, c.a * fade))


# --- Liquid pools -----------------------------------------------------------------------------------

## The pre-rendered pool sheet (art/fx_art.py; keep the layout in sync): POOL_VARIANTS splat shapes,
## three rows each (stain in column 0, liquid body, white sheen), POOL_FRAMES columns of one wobble loop.
## A pool of radius 1.0 is POOL_R px; frames are POOL_FW x POOL_FH, centred.
const POOL_SHEET := preload("res://assets/sprites/pools.png")
const POOL_VARIANTS := 4
const POOL_FRAMES := 8
const POOL_FW := 64
const POOL_FH := 40
const POOL_R := 24.0
const POOL_WOBBLE_PERIOD := 2.85
## Pools redraw every frame while they splat out, then every POOL_REDRAW_EVERY physics ticks
## (staggered by _phase).
const SPLAT_TIME := 0.3
const POOL_REDRAW_EVERY := 3
const FIRE_REDRAW_EVERY := 2
## Flames for each circle of a line after the first, as a share of a single fire's.
const LINE_FLAMES := 0.5
## The char under a fire fades over its last moments.
const SCORCH_FADE := 0.6
var _phase := 0
var _variants := PackedInt32Array()
## Seconds the splat takes to spread to full size, and the share of the duration spent drying up.
const POOL_SPREAD := 0.22
const POOL_DRY := 0.35


## The pool's fixed shape: one of the painted splats per offset, and the droplets thrown clear of it.
## Cosmetic RNG seeded from the position, never a gameplay stream.
func _start_pool() -> void:
	_fx_rng.seed = hash(Vector2i(global_position)) ^ int(duration * 1000.0)
	_phase = _fx_rng.randi() % POOL_REDRAW_EVERY
	for i in offsets.size():
		_variants.append(_fx_rng.randi() % POOL_VARIANTS)
		for k in _fx_rng.randi_range(4, 7):
			var a := _fx_rng.randf() * TAU
			var d := radius * _fx_rng.randf_range(1.05, 1.4)
			_drops.append([i, Vector2.from_angle(a) * d, radius * _fx_rng.randf_range(0.06, 0.14)])


## Bubbles rise in the wet part of the pool, fewer as it dries.
func _process_pool(delta: float) -> void:
	var wet := 1.0 - _dryness()
	_bubble_debt += delta * clampf(radius * 0.25, 2.0, 7.0) * offsets.size() * wet
	while _bubble_debt >= 1.0:
		_bubble_debt -= 1.0
		var a := _fx_rng.randf() * TAU
		var d := sqrt(_fx_rng.randf()) * radius * 0.7 * _spread()
		_bubbles.append([_fx_rng.randi() % offsets.size(), Vector2.from_angle(a) * d, 0.0,
			_fx_rng.randf_range(0.45, 0.9), radius * _fx_rng.randf_range(0.07, 0.13)])
	var keep: Array = []
	for b: Array in _bubbles:
		b[2] = float(b[2]) + delta
		if float(b[2]) < float(b[3]) + 0.15:
			keep.append(b)
	_bubbles = keep


## 0..1: how far the splat has spread (fast, easing out, with a slight overshoot that settles).
func _spread() -> float:
	var t := clampf(_t / POOL_SPREAD, 0.0, 1.0)
	var ease_out := 1.0 - pow(1.0 - t, 3.0)
	return ease_out + 0.06 * sin(t * PI)


## 0..1: how dried up it is (0 until the last POOL_DRY of its time).
func _dryness() -> float:
	var dry_time := maxf(0.3, duration * POOL_DRY)
	return clampf(1.0 - (duration - _t) / dry_time, 0.0, 1.0)


## One layer of the painted pool, scaled to the radius (the sheet is already squashed to the floor).
func _pool_layer(at: Vector2, scale: float, region: Rect2, tint: Color) -> void:
	var k := radius * scale / POOL_R
	draw_set_transform(at, 0.0, Vector2(k, k))
	draw_texture_rect_region(POOL_SHEET, Rect2(-POOL_FW * 0.5, -POOL_FH * 0.5, POOL_FW, POOL_FH), region, tint)


## Layers, bottom up: a dark wet stain, the liquid body, a lighter surface, glints that drift with the
## wobble, then bubbles (a swelling dome with a highlight, popping into a ring and a few specks).
func _draw_pool() -> void:
	var spread := _spread()
	var dry := _dryness()
	var shrink := spread * (1.0 - 0.35 * dry)
	var deep := color.darkened(0.55)
	var body := color.darkened(0.15)
	var surface := color.lightened(0.15)
	var alive := 1.0 - dry
	var frame := int(_t * POOL_FRAMES / POOL_WOBBLE_PERIOD) % POOL_FRAMES
	for i in offsets.size():
		var o := offsets[i]
		var v: int = _variants[i]
		# The damp stain where it has already soaked in (stays a touch larger as the pool shrinks).
		_pool_layer(o, spread, Rect2(0, POOL_FH * 3 * v, POOL_FW, POOL_FH), Color(color, 0.32 * (1.0 - 0.6 * dry)))
		if shrink > 0.05 and alive > 0.0:
			_pool_layer(o, shrink, Rect2(POOL_FW * frame, POOL_FH * (3 * v + 1), POOL_FW, POOL_FH),
				Color(color, (0.55 * alive + 0.1) / 0.65))
			_pool_layer(o, shrink, Rect2(POOL_FW * frame, POOL_FH * (3 * v + 2), POOL_FW, POOL_FH), Color(1, 1, 1, alive))
	draw_set_transform(Vector2.ZERO)
	# Stray droplets thrown clear of the splat; they soak in first.
	for d: Array in _drops:
		var at: Vector2 = offsets[int(d[0])] + (d[1] as Vector2) * Vector2(1.0, SQUASH) * spread
		var r: float = float(d[2]) * clampf(1.0 - dry * 1.6, 0.0, 1.0)
		if r <= 0.3:
			continue
		draw_set_transform(at, 0.0, Vector2(1.0, SQUASH))
		FastDraw.disc(self, Vector2.ZERO, r, Color(body, 0.7))
		FastDraw.disc(self, Vector2(-r * 0.3, -r * 0.3), r * 0.4, Color(surface.lightened(0.3), 0.5))
		draw_set_transform(Vector2.ZERO)
	for b: Array in _bubbles:
		var at: Vector2 = offsets[int(b[0])] + (b[1] as Vector2) * Vector2(1.0, SQUASH)
		var age: float = b[2]
		var life: float = b[3]
		var size: float = b[4]
		if age < life:
			# Swelling dome: lit from the top left, a dark lip where it meets the pool.
			var r := size * sqrt(age / life)
			FastDraw.disc(self, at + Vector2(0, -r * 0.4 + 0.6), r, Color(deep, 0.7))
			FastDraw.disc(self, at + Vector2(0, -r * 0.4), r, Color(body.lightened(0.1), 0.85))
			FastDraw.disc(self, at + Vector2(-r * 0.35, -r * 0.8), maxf(0.5, r * 0.3), Color(1, 1, 1, 0.6))
		else:
			# Pop: a ring that spreads and fades, and a few specks flicked up.
			var p := (age - life) / 0.15
			draw_set_transform(at, 0.0, Vector2(1.0, SQUASH))
			FastDraw.ring(self, Vector2.ZERO, size * (1.0 + 1.2 * p), Color(surface.lightened(0.25), 0.6 * (1.0 - p)), 1.0)
			draw_set_transform(Vector2.ZERO)
			for k in 3:
				var dir := Vector2.from_angle(-PI * 0.5 + (k - 1) * 0.9)
				draw_rect(Rect2(at + dir * size * (1.0 + 2.5 * p) + Vector2(0, -2.0 * p), Vector2.ONE), Color(surface.lightened(0.3), 1.0 - p))
