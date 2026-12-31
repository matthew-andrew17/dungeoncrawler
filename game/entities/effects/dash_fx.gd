class_name DashFx
extends LookFx
## The wake of a dodge or a dash (a skill's `params.wake`, AttackLook.WAKES): after-images of the contestant in
## some, and whatever their kind sheds. Sits beside them in the world and follows for as long as the move lasts.

const EVERY := 0.035
const GHOST_FADE := 0.24
## Wakes that leave the body's own outline behind, tinted.
const GHOSTS: Array[StringName] = [&"ghost", &"shade", &"arcane", &"grave", &"steel", &"wind", &"chi", &"fire"]

var who: PlayerCharacter
var _moving := 0.0
var _next := 0.0
var _last := Vector2.ZERO
## Where they were a physics step ago: the wake is shed there, so it never shows up ahead of the drawn body
## (which physics interpolation keeps up to a step behind the real one).
var _behind := Vector2.ZERO
var _ghosts: Array[ActorSprite] = []
## A somersault: the body leaves its outline in the air without going anywhere.
var _tumbling := false


func _init() -> void:
	# After-images stand still. Interpolated, a new one is drawn sliding in from the world's origin until the next
	# physics step: a copy of the contestant flashing across the room (Matt, 2026-12-29).
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


static func make(player: PlayerCharacter, p_kind: StringName, p_color: Color, seconds: float) -> void:
	if player.world == null:
		return
	var fx := DashFx.new()
	fx.kind = p_kind
	fx.color = p_color
	fx.who = player
	fx._moving = seconds
	fx._last = player.global_position
	fx._behind = player.global_position
	fx.life = seconds + GHOST_FADE
	player.world.add_child(fx)
	fx.shed(player.global_position)


## The wake of a somersault (Flurry): sheds for as long as they are in the air, moving or not.
static func tumble(player: PlayerCharacter, p_kind: StringName, p_color: Color, seconds: float) -> void:
	if player.world == null:
		return
	var fx := DashFx.new()
	fx.kind = p_kind
	fx.color = p_color
	fx.who = player
	fx._tumbling = true
	fx._moving = seconds
	fx._next = EVERY
	fx._behind = player.global_position
	fx.life = seconds + GHOST_FADE
	fx.z_index = PlayerCharacter.FLIP_Z - 1
	player.world.add_child(fx)


## A blink has no in-between: sheds at both ends and along the line.
static func jump(player: PlayerCharacter, p_kind: StringName, p_color: Color, from: Vector2) -> void:
	if player.world == null:
		return
	var fx := DashFx.new()
	fx.kind = p_kind
	fx.color = p_color
	fx.who = player
	fx.life = GHOST_FADE + 0.1
	player.world.add_child(fx)
	for i in 4:
		fx.shed(from.lerp(player.global_position, i / 3.0))


func _process(delta: float) -> void:
	super(delta)
	for g in _ghosts:
		g.modulate.a = maxf(0.0, g.modulate.a - delta / GHOST_FADE * 0.7)


func _physics_process(delta: float) -> void:
	if _t > _moving or not is_instance_valid(who):
		return
	_next -= delta
	if _tumbling and not who.is_flipping():
		_moving = 0.0
		return
	if _next <= 0.0 and (_tumbling or _behind.distance_to(_last) > 3.0):
		_next = EVERY
		_last = _behind
		shed(_last)
	_behind = who.global_position


## One step of the wake, at a world position.
func shed(at: Vector2) -> void:
	if GHOSTS.has(kind) and is_instance_valid(who):
		_ghosts.append(who.after_image(self, at, color, 0.7))
	var world := get_parent()
	var up := Vector2.UP
	match kind:
		&"dust", &"rock":
			_puff(world, at, 2, FxParticles.DUST, 4.0, 7.0)
			if kind == &"rock":
				_chips(world, at, 4, [Color(0.78, 0.68, 0.5), Color(0.5, 0.42, 0.3), Color(0.35, 0.3, 0.2, 0.0)], 110.0, 3.0)
		&"shade":
			_puff(world, at + up * 6.0, 2, [Color(0.25, 0.15, 0.45, 0.8), Color(0.1, 0.06, 0.2, 0.6), Color(0.03, 0.02, 0.08, 0.0)], 5.0, 9.0)
		&"arcane", &"chi":
			_chips(world, at + up * 8.0, 4, ramp(color), 30.0, 2.0, -40.0)
		&"fire":
			_chips(world, at + up * 4.0, 5, FxParticles.FIRE, 30.0, 4.0, -80.0)
		&"grave":
			_puff(world, at + up * 4.0, 2, [Color(0.6, 1.0, 0.75, 0.7), Color(0.2, 0.7, 0.45, 0.5), Color(0.05, 0.25, 0.15, 0.0)], 4.0, 7.0)
		&"gold":
			_chips(world, at + up * 9.0, 4, ramp(Color(1.0, 0.82, 0.35)), 50.0, 2.0, 60.0)
		&"coins":
			_chips(world, at + up * 6.0, 3, [Color(1.0, 0.92, 0.5), Color(1.0, 0.8, 0.3), Color(0.8, 0.55, 0.15, 0.0)], 120.0, 3.0)
		&"paper":
			_flakes(world, at + up * 8.0, 3, [Color(0.98, 0.95, 0.86), Color(0.9, 0.86, 0.74), Color(0.8, 0.76, 0.65, 0.0)])
		&"leaves":
			_flakes(world, at + up * 4.0, 3, [Color(0.55, 0.75, 0.3), Color(0.4, 0.55, 0.22), Color(0.45, 0.35, 0.15, 0.0)])
		&"slosh":
			_chips(world, at + up * 8.0, 4, ramp(Color(0.95, 0.68, 0.25)), 70.0, 2.0)
		&"blood":
			_chips(world, at + up * 6.0, 4, ramp(Color(0.8, 0.06, 0.08)), 60.0, 3.0)


func _draw() -> void:
	if _tumbling:
		if is_instance_valid(who) and who.is_flipping():
			# The heels' path round the body.
			var turn := who.flip_turn()
			var trail := clampf(absf(turn), 0.0, 3.6) * signf(turn)
			crescent(19.0, 7.0, turn + PI * 0.5 - trail, turn + PI * 0.5, color, 0.85, 1.0, who.flip_centre() - position)
	elif kind == &"notes":
		for i in 4:
			var a := 1.0 - progress()
			note(_last - position + Vector2(-10 + i * 7, -6.0 - 18.0 * progress() - 4.0 * (i % 2)), Color(color.lightened(0.3), a), i % 2 == 0)
	elif kind in [&"steel", &"wind"] and is_instance_valid(who) and _t < _moving:
		# Speed lines, level with the shoulders and the knees.
		var back := (_last - who.global_position).normalized()
		for i in 3:
			var o := who.global_position - position + Vector2(0, -4.0 - 6.0 * i)
			PixelBrush.line(self, o + back * 8.0, o + back * (22.0 + 6.0 * (i % 2)), Color(color.lightened(0.4), 0.7))


func _chips(world: Node, at: Vector2, n: int, colors: Array[Color], speed: float, size: float, gravity: float = 260.0) -> void:
	var fx := FxParticles.make(world, gravity < 100.0)
	fx.pixel = true
	for i in n:
		fx.emit(at, Vector2.from_angle(rng.randf() * TAU) * speed * rng.randf_range(0.2, 0.6), rng.randf_range(0.3, 0.55), size, 1.0, colors,
			{"vz": rng.randf_range(10.0, 60.0) if gravity > 0.0 else 8.0, "gravity": gravity, "drag": 1.5, "shape": FxParticles.Shape.SQUARE})


func _puff(world: Node, at: Vector2, n: int, colors: Array[Color], s0: float, s1: float) -> void:
	var fx := FxParticles.make(world, false, 0)
	fx.pixel = true
	for i in n:
		fx.emit(at + Vector2(rng.randf_range(-4, 4), rng.randf_range(-2, 2)), Vector2(rng.randf_range(-12, 12), 0), rng.randf_range(0.3, 0.5), s0, s1, colors,
			{"vz": 10.0})


func _flakes(world: Node, at: Vector2, n: int, colors: Array[Color]) -> void:
	var fx := FxParticles.make(world, false)
	fx.pixel = true
	for i in n:
		fx.emit(at, Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(10.0, 45.0), rng.randf_range(0.5, 0.9), 4.0, 3.0, colors,
			{"vz": rng.randf_range(20.0, 50.0), "gravity": 90.0, "drag": 2.0, "spin": rng.randf_range(4.0, 12.0), "shape": FxParticles.Shape.FLAKE})
