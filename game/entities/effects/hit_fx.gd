class_name HitFx
extends LookFx
## The mark a contestant's blow or shot leaves on whoever it lands on (AttackLook "hit" and SHOT_HITS): a cut,
## a gouge, a crack, spilled coins. Drawn at chest height in the world, gone in a fifth of a second.

var dir := Vector2.RIGHT
var big := false


static func make(world: Node, p_kind: StringName, at: Vector2, p_dir: Vector2, p_color: Color, p_big: bool = false) -> void:
	if world == null or p_kind == &"":
		return
	var fx := HitFx.new()
	fx.kind = p_kind
	fx.position = at
	fx.dir = p_dir.normalized() if p_dir.length() > 0.01 else Vector2.RIGHT
	fx.color = p_color
	fx.big = p_big
	fx.life = 0.24 if p_big else 0.18
	world.add_child(fx)


func _begin() -> void:
	z_index = 2
	var up := Vector2.UP
	match kind:
		&"cut", &"slit", &"pierce":
			spray(Vector2.ZERO, dir, 5, 0.6, 150.0, ramp(Color(0.95, 0.95, 0.85)), {"glow": true, "shape": FxParticles.Shape.STREAK, "time": 0.22})
		&"gore":
			spray(Vector2.ZERO, dir, 14 if big else 8, 0.8, 140.0, ramp(Color(0.7, 0.04, 0.07)), {"size": 3.0, "time": 0.5, "z": 6.0})
		&"clang":
			spray(Vector2.ZERO, dir, 6, 1.2, 130.0, FxParticles.EMBER, {"glow": true, "shape": FxParticles.Shape.STREAK, "time": 0.25})
		&"crack":
			spray(Vector2.ZERO, dir, 9, 1.2, 90.0, [Color(0.75, 0.7, 0.62), Color(0.5, 0.46, 0.4), Color(0.3, 0.27, 0.24, 0.0)], {"size": 3.0, "end": 2.0, "z": 6.0})
		&"star":
			spray(Vector2.ZERO, up, 10 if big else 5, 2.4, 90.0, ramp(color), {"glow": true, "gravity": 90.0, "time": 0.5})
		&"splash":
			spray(Vector2.ZERO, dir, 10, 1.0, 110.0, ramp(Color(0.95, 0.68, 0.25)), {"size": 2.0, "z": 8.0})
		&"fire":
			spray(Vector2.ZERO, dir, 9, 1.4, 90.0, FxParticles.FIRE, {"glow": true, "size": 4.0, "end": 1.0, "gravity": -60.0, "vz": 20.0})
		&"grave", &"shade":
			spray(Vector2.ZERO, up, 6, 1.6, 40.0, ramp(color), {"size": 3.0, "end": 1.0, "gravity": -50.0, "vz": 14.0, "shape": FxParticles.Shape.PUFF, "time": 0.5})
		&"paper":
			spray(Vector2.ZERO, dir, 7, 1.3, 90.0, [Color(0.98, 0.95, 0.86), Color(0.9, 0.86, 0.74), Color(0.8, 0.76, 0.65, 0.0)],
				{"size": 4.0, "end": 3.0, "gravity": 90.0, "time": 0.7, "shape": FxParticles.Shape.FLAKE})


func _draw() -> void:
	var k := ease_out(progress())
	var a := 1.0 - progress()
	var across := dir.orthogonal()
	var r := 15.0 if big else 10.0
	match kind:
		&"cut":
			var d := (across + dir * 0.5).normalized()
			stroke(-d * r * k, d * r * k, 4.0 * a, Color(color, a))
		&"slit":
			for s: float in [-1.0, 1.0]:
				var d := (across * s + dir * 0.8).normalized()
				stroke(-d * r * k, d * r * k, 3.0 * a, Color(color, a))
		&"gore":
			for i in 3:
				var o := dir * (i - 1) * 5.0
				stroke(o - across * r * k, o + (across + dir * 0.4) * r * k, 3.0 * a, Color(0.85, 0.06, 0.1, a), Color(1.0, 0.65, 0.6, a))
		&"pierce":
			stroke(-dir * 6.0, dir * (r + 8.0) * k, 3.0 * a, Color(color, a))
			_spokes(4, 3.0 + 5.0 * k, 3.0, Color(1, 1, 1, a), 0.78)
		&"clang":
			_spokes(6, 5.0 + 6.0 * k, 4.0 * a, Color(1.0, 0.95, 0.7, a), 0.3)
		&"thump":
			PixelBrush.disc(self, Vector2.ZERO, 5.0 * (1.0 - k) + 1.0, 5.0 * (1.0 - k) + 1.0, Color(1, 1, 1, a))
			_spokes(8 if big else 5, 6.0 + 5.0 * k, 3.0 * a, Color(color.lightened(0.3), a), 0.2)
		&"crack":
			for i in 5:
				jagged(Vector2.ZERO, Vector2.from_angle(TAU * i / 5.0 + 0.5) * r * k, 2.0, 3, Color(1.0, 0.95, 0.85, a), 1)
			PixelBrush.ring(self, Vector2(0, 8), r * 1.1 * k, Color(0.75, 0.7, 0.62, a), 2)
		&"star":
			glint(Vector2.ZERO, r * (1.0 - 0.6 * k), Color(1.0, 0.95, 0.65, a))
			_spokes(4, r * 0.6 * k, 4.0 * a, Color(color, a), 0.78)
		&"shade":
			crescent(r, 5.0, across.angle() - 1.2, across.angle() - 1.2 + 2.4 * k, Color(0.4, 0.25, 0.75), a, 1.0)
		&"coins":
			for i in 4 if big else 2:
				coin(Vector2((i - 1.5) * 6.0 * k, -5.0 - (16.0 + 3.0 * i) * sin(progress() * PI * 0.8)), _t * 24.0 + i)
			glint(Vector2.ZERO, 6.0 * a, Color(1.0, 0.92, 0.55, a))
		&"ring":
			for i in 2:
				var rr := (r + 4.0) * clampf(k * 1.3 - i * 0.3, 0.0, 1.0)
				_oval(dir * 3.0 * i, rr * 0.45, rr, Color(color.lightened(0.4), a))
		&"splash":
			_oval(Vector2.ZERO, r * k, r * 0.6 * k, Color(1.0, 0.8, 0.4, a))
		&"points":
			# Three lit points, joined.
			var pts := [Vector2(-4, -6), Vector2(5, -1), Vector2(-2, 6)]
			for i in 3:
				if k > i * 0.25:
					PixelBrush.line(self, pts[i], pts[(i + 1) % 3], Color(color, a * 0.7))
					glint(pts[i], 3.0 * a, Color(0.8, 1.0, 1.0, a))
		&"note":
			for i in 3:
				note(Vector2.from_angle(TAU * i / 3.0 - 1.2) * (4.0 + 11.0 * k), Color(color.lightened(0.3), a), i == 1)
			_oval(Vector2.ZERO, r * k, r * 0.8 * k, Color(color, a * 0.7))
		&"arcane":
			for i in 6:
				var at := Vector2.from_angle(TAU * i / 6.0 + k * 1.5) * (3.0 + r * k)
				PixelBrush.line(self, at * 0.6, at, Color(color, a), 1)
				px(at, Color(1, 1, 1, a), 2)
		&"grave":
			# Two sockets and a jaw, for as long as you'd want to see them.
			var o := Vector2(0, -3.0 - 8.0 * k)
			PixelBrush.disc(self, o, 5.0, 4.5, Color(color, a * 0.7))
			px(o + Vector2(-3, -1), Color(0.02, 0.1, 0.06, a), 2)
			px(o + Vector2(1, -1), Color(0.02, 0.1, 0.06, a), 2)
			for i in 3:
				px(o + Vector2(-2 + i * 2, 4), Color(color.lightened(0.4), a))


func _spokes(n: int, from: float, length: float, c: Color, turn: float) -> void:
	for i in n:
		var d := Vector2.from_angle(TAU * i / n + turn)
		PixelBrush.line(self, d * from, d * (from + length), c, 2)


func _oval(at: Vector2, rx: float, ry: float, c: Color) -> void:
	var n := maxi(10, int(TAU * maxf(rx, ry) * 0.7))
	var tilt := dir.angle()
	for i in n:
		var a := TAU * i / n
		px(at + Vector2(cos(a) * rx, sin(a) * ry).rotated(tilt), c, 2)
