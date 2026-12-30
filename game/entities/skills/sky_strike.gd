class_name SkyStrike
extends Node2D
## One thing coming down on one spot (the `barrage` delivery: Arrow Rain, Meteor, The Bell): a mark on the floor,
## whatever it is falling onto it, and the blast. The origin is the spot. Damage lands when it does.

const HEIGHT := 190.0
## How long what fell stays in the floor before it fades.
const STUCK := 0.7

## AttackLook.SKIES.
var look: StringName = &"arrow"
var radius := 16.0
var fall := 0.4
var spec: DamageSpec
var color := Color.WHITE
var noise := 0.0
## A second, wider ring rolling out from where it lands: {radius, share} (The Bell).
var ring: Dictionary = {}
## Leaves the floor burning (Meteor): the pool's own spec, bitten every SkillZone.DEFAULT_TICK for `zone_time`.
var zone_spec: DamageSpec = null
var zone_time := 0.0
var _t := 0.0
var _landed := false
var _lean := 0.0


func setup(at: Vector2, p_radius: float, p_fall: float, p_spec: DamageSpec, p_look: StringName, p_color: Color) -> SkyStrike:
	position = at
	radius = p_radius
	fall = maxf(0.05, p_fall)
	spec = p_spec
	look = p_look
	color = p_color
	# Everything in one shower comes from the same side, a little unevenly.
	_lean = 34.0 + float(hash(Vector2i(at)) % 14)
	return self


func _physics_process(delta: float) -> void:
	_t += delta
	if not _landed and _t >= fall:
		_landed = true
		_land()
	if _t >= fall + STUCK:
		queue_free()
	queue_redraw()


func _land() -> void:
	var world := get_parent()
	if look == &"rock":
		var spikes := FlameNova.new().setup(Faction.PLAYER, global_position, radius, spec, color, noise)
		spikes.look = &"earth"
		world.add_child(spikes)
	else:
		world.add_child(Explosion.new().setup(Faction.PLAYER, global_position, radius, spec, color, noise))
	if not ring.is_empty():
		var late := spec.share(float(ring.share))
		late.status = {}
		var toll := FlameNova.new().setup(Faction.PLAYER, global_position, float(ring.radius), late, color)
		toll.look = &"sound"
		world.add_child(toll)
	if zone_spec and zone_time > 0.0:
		SkillZone.ground_layer(world).add_child(SkillZone.new().setup(Faction.PLAYER, global_position, PackedVector2Array(), radius * 0.85,
			zone_time, SkillZone.DEFAULT_TICK, zone_spec, color))


func _draw() -> void:
	var k := clampf(_t / fall, 0.0, 1.0)
	var fade := 1.0 if not _landed else clampf(1.0 - (_t - fall) / STUCK, 0.0, 1.0)
	if not _landed:
		PixelBrush.disc(self, Vector2.ZERO, radius * k, radius * k * PixelBrush.ISO, Color(0, 0, 0, 0.3 * k))
		PixelBrush.ring(self, Vector2.ZERO, radius, Color(color, 0.35 + 0.4 * k), 1)
	# It speeds up as it comes.
	var up := HEIGHT * (1.0 - k * k)
	var at := Vector2(-_lean * up / HEIGHT, -up)
	var down := Vector2(_lean, HEIGHT).normalized()
	match look:
		&"arrow":
			PixelBrush.arrow(self, at, down, 13.0, fade, color)
			if not _landed:
				PixelBrush.line(self, at - down * 14.0, at - down * 34.0, Color(1, 1, 0.9, 0.3), 1)
		&"star":
			if _landed:
				return
			for i in 6:
				PixelBrush.disc(self, at - down * (5.0 + 6.0 * i), 4.0 - 0.5 * i, 4.0 - 0.5 * i, Color(color, 0.5 - 0.07 * i))
			for i in 4:
				var arm := Vector2.from_angle(TAU * i / 4.0 + _t * 9.0) * 7.0
				PixelBrush.line(self, at, at + arm, color.lightened(0.3), 1)
			PixelBrush.disc(self, at, 3.0, 3.0, Color.WHITE)
		&"meteor":
			if _landed:
				return
			for i in 3:
				PixelBrush.flame(self, at - down * (10.0 + 9.0 * i) + Vector2(0, 8), 20.0 - 4.0 * i, 34.0 - 5.0 * i, _t * 24.0 + i * 2.0, 0.85 - 0.2 * i)
			PixelBrush.blob(self, at + Vector2(0, -10), 11.0, Color(0.28, 0.17, 0.14))
			for i in 4:
				PixelBrush.dot(self, at + Vector2(-5 + i * 3, -13 + (i * 5) % 8), Color(1.0, 0.6, 0.15), 2)
		&"rock":
			if not _landed:
				PixelBrush.blob(self, at + Vector2(0, -6), 7.0, color.darkened(0.2))
				PixelBrush.line(self, at + Vector2(-3, -9), at + Vector2(2, -10), color.lightened(0.35), 1)
		&"bell":
			_draw_bell(at + (Vector2(sin(_t * 55.0) * 1.5, 0) if _landed else Vector2.ZERO), fade)


## A temple bell, mouth down, two heads taller than anyone under it.
func _draw_bell(foot: Vector2, fade: float) -> void:
	var dark := Color(color.darkened(0.5), fade)
	var body := Color(color.darkened(0.12), fade)
	var light := Color(color.lightened(0.4), fade)
	for y in 38:
		# Straight shoulders, a waist, and a lip that flares.
		var f := y / 37.0
		var half := roundf(20.0 - 5.0 * minf(1.0, f * 3.0) - 9.0 * maxf(0.0, f - 0.72) / 0.28 * maxf(0.0, f - 0.72) / 0.28)
		var row := (foot + Vector2(-half, -y - 1)).floor()
		draw_rect(Rect2(row, Vector2(half * 2.0, 1)), dark)
		draw_rect(Rect2(row + Vector2(1, 0), Vector2(half * 2.0 - 2.0, 1)), body)
		draw_rect(Rect2(row + Vector2(4, 0), Vector2(3, 1)), light)
		draw_rect(Rect2(row + Vector2(half * 2.0 - 7.0, 0), Vector2(6, 1)), Color(color.darkened(0.32), fade))
	for y: int in [4, 14, 28]:
		draw_rect(Rect2((foot + Vector2(-14, -y)).floor(), Vector2(28, 1)), dark)
	PixelBrush.ring(self, foot + Vector2(0, -40), 4.0, dark, 2)
