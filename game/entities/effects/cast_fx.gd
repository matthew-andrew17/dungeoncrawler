class_name CastFx
extends LookFx
## The moment a spell, a song or a shot leaves the hand (AttackLook.SHOT_CASTS): each school gathers something else.

var dir := Vector2.RIGHT


static func make(player: Node2D, p_kind: StringName, hand: Vector2, p_dir: Vector2, p_color: Color) -> void:
	var fx := CastFx.new()
	fx.kind = p_kind
	fx.dir = p_dir.normalized()
	fx.position = hand + fx.dir * 8.0
	fx.color = p_color
	fx.life = 0.26
	player.add_child(fx)


func _begin() -> void:
	z_index = 1
	match kind:
		&"fire":
			spray(Vector2.ZERO, dir, 7, 0.7, 70.0, FxParticles.FIRE, {"glow": true, "size": 4.0, "end": 1.0, "gravity": -50.0, "vz": 14.0, "z": 0.0})
		&"rubble":
			spray(Vector2(0, 10), Vector2.UP, 7, 1.2, 40.0, [Color(0.75, 0.66, 0.5), Color(0.5, 0.42, 0.3), Color(0.35, 0.3, 0.22, 0.0)], {"size": 3.0, "vz": 80.0})
		&"paper":
			spray(Vector2.ZERO, dir, 4, 1.4, 60.0, [Color(0.98, 0.95, 0.86), Color(0.9, 0.86, 0.74), Color(0.8, 0.76, 0.65, 0.0)],
				{"size": 4.0, "end": 3.0, "gravity": 80.0, "shape": FxParticles.Shape.FLAKE})


func _draw() -> void:
	var k := ease_out(progress())
	var a := 1.0 - progress()
	match kind:
		&"arcane":
			# A rune ring turning on edge, snapped open by the bolt.
			_ring(3.0 + 7.0 * k, k * 2.0, 8, Color(color, a))
			_ring(2.0 + 3.5 * k, -k * 3.0, 4, Color(1, 1, 1, a))
		&"grave":
			for i in 5:
				var u := fmod(i / 5.0 + k, 1.0)
				var at := Vector2.from_angle(TAU * i / 5.0 + k * 3.0) * 10.0 * (1.0 - k)
				PixelBrush.line(self, at, at * 0.5 + Vector2(0, -4.0 * u), Color(color, a), 2)
			PixelBrush.disc(self, Vector2.ZERO, 5.0 * a, 5.0 * a, Color(0.02, 0.12, 0.08, a))
		&"note":
			for i in 3:
				var half := 0.7
				var r := (4.0 + 4.0 * i) * (0.6 + 0.6 * k)
				for j in 7:
					px(Vector2.from_angle(dir.angle() - half + half * 2.0 * j / 6.0) * r, Color(color.lightened(0.2), a), 2)
		&"fire":
			PixelBrush.flame(self, Vector2(0, 4), 8.0 * a + 2.0, 13.0 * a, _t * 30.0, a)
		&"rubble":
			PixelBrush.ring(self, Vector2(0, 12), 5.0 + 10.0 * k, Color(color, a), 2)
		&"paper":
			glint(Vector2.ZERO, 5.0 * a, Color(1.0, 0.96, 0.8, a))


func _ring(r: float, turn: float, ticks: int, c: Color) -> void:
	var tilt := dir.angle()
	for i in 24:
		var t := TAU * i / 24.0
		px(Vector2(cos(t) * r * 0.45, sin(t) * r).rotated(tilt), c)
	for i in ticks:
		var t := TAU * i / ticks + turn
		px(Vector2(cos(t) * (r + 2.0) * 0.45, sin(t) * (r + 2.0)).rotated(tilt), Color(1, 1, 1, c.a), 2)
